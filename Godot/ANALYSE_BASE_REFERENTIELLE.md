# Analyse de la base référentielle APK

Analyse des APK du dossier `base référentielle/` pour en tirer l'inspiration graphique,
la position de caméra et les boucles de gameplay du portage Godot.

## 1. Fichiers analysés

| Fichier | Taille | Paquet | Résultat |
| --- | --- | --- | --- |
| `hotel-empire-tycoon.apk` | 23 Mo | `com.aptoide.android.aptoidegames` v1.23.4 | **Faux tycoon** : installateur/SPA Aptoide Games (même SHA-256 que les deux suivants) |
| `idle-police-tycoon.apk` | 23 Mo | identique | Identique octet pour octet |
| `police-chief.apk` | 23 Mo | identique | Identique octet pour octet |
| `prison-empire-tycoon-mod_4.6.1-an1.com.apk` | 518 Mo | `com.codigames.idle.prison.empire.manager.tycoon` v4.6.1 | **Prison Empire Tycoon** (Codigames), Unity IL2CPP v31 |
| `Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk` | 217 Mo | `com.lumber.inc` v1.13.4 (code 2036) | **Lumber Inc** (AppQuantum), Unity 6000.3.28f1, IL2CPP v39 |

Les trois fichiers de 23 Mo sont strictement identiques (SHA-256
`657522176b1c481645efea69d9d8c0ae1d13512cb392d3f0246447003d8cf0ec`). Le manifeste ne
déclare que `AptoideApplication` / `MainActivity` et les ressources sont des templates
publicitaires AppLovin/MAX (`video202`, `video904`, `ecPlayable`, `customWebview`…).
Ils ne contiennent aucun jeu de tycoon et n'ont donc pas pu servir de référence.

### Méthode de décompilation

- **Prison Empire Tycoon** : `libil2cpp.so` + `global-metadata.dat` extraits de l'APK,
  dump complet avec **Il2CppDumper 6.7.46** (`dump.cs` de 33 Mo, DLL factices, littéraux),
  extraction des `TextAsset` de localisation (XML EN/FR : `EN_UI` 1 112 clés, `EN_ZONES`,
  `EN_TUTORIAL`, `EN_ITEMS`, `EN_CARDS`…) et des bundles Unity (`data.unity3d`,
  `datapack.unity3d`) avec **UnityPy** : 2 068 285 objets, 6 caméras ; exportés : 41 textures
  et 1 690 sprites du bundle de chargement (`data.unity3d`), 261 textures, 230 sprites,
  532 TextAssets et 10 118 maillages du datapack.
- **Lumber Inc** : XAPK décompressé (APK de base + `config.armeabi_v7a.apk`), métadonnées
  IL2CPP v39 décodées avec **REA** (28 646 types, 201 001 méthodes, 110 159 champs,
  28 720 littéraux, 142 images), inspection des données Unity de l'APK de base avec
  UnityPy : 47 sprites, 68 textures, 7 TextAssets, 13 maillages primitifs et 4 Canvas
  techniques exportés. Le catalogue Addressables (7 720 entrées) pointe vers des bundles
  distants (`$$url$$/assets/addressables`) absents du XAPK.
- Les APK n'ont pas été exécutés en jeu : la virtualisation matérielle (VT-x) est
  désactivée dans le micrologiciel de ce PC et l'émulateur en émulation logicielle
  (TCG) plante au démarrage. L'émulateur Android 34.2.16, l'image système Android 11
  et l'AVD `tycoon_api30` sont installés et prêts ; le comportement est déduit des
  scripts IL2CPP, des assets, des textes et des classes de caméra.

## 2. Prison Empire Tycoon (Codigames)

### Style graphique

- **3D low-poly stylisée, éclairage plat et couleurs très saturées** : pièces en coupe
  isométrique (cellules, douches, infirmerie, parloir, visite…) aux murs clairs et sols
  en carrelage bleu/gris, mobilier coloré (orange, jaune, cyan, rouge).
- **Personnages cartoon trapus** : grosse tête, épaules larges, membres courts, aplats
  de couleur et contours marqués (logo « Prison Empire Tycoon » en lettres crème et
  dégradé orange, contours bleu marine ; prisonnier en combinaison orange, poings levés).
- **UI « candy » dense** : panneaux bleu nuit, boutons arrondis orange/jaune et violets,
  bordures épaisses, icônes pictographiques blanches sur carrés arrondis, badges de
  rareté (commun gris, rare bleu, épique violet, légendaire doré), bannières
  promotionnelles illustrées, cœurs/étoiles/pièces dorées, brillances radiales.
- Palette dominante : **bleu nuit + orange/or + violet + cyan**, avec des accents
  verts (stress, validation) et rouges (alertes).

### Caméra

- Caméra de jeu **perspective, FOV 35°**, near 0.3 / far 1000, depth 95 (préfabriqué
  `Camera` du datapack).
- Caméras secondaires : `UI Camera` orthographique (size 5.4), `TutorialCamera`
  orthographique (culling limité au tutoriel), caméra d'écran de démarrage orthographique
  isométrique (size 10).
- Contrôle par scripts `CameraBounds3d` + `CameraBounds3dZoom` + `CameraInsideVolume3d` :
  - **pan par glissement** avec inertie et coins de bornes (`bounds corners`) ;
  - **zoom par pincement** (et molette) borné par niveau de prison :
    `PrisonLevelCameraSettings` (maximumZoom, minimumZoom, pinchFactor, zoneZoom,
    zoom prisonnier), avec `ApplyZoomFactorPerspective` **et**
    `ApplyZoomFactorOrthographic` ;
  - **focus animé** `Focus(Vector3, zoomFactor, duration = 0.5)` avec easing
    (`ZoomInOnPrisonEase`, `ZoomInOnPrisonDuration`), suivi de cible
    (`FollowRiotTarget`, `CenterCameraOnPrisonerInCell`), verrouillage de caméra
    (`LockCamera`, `LockCameraOnElement`) pour tutoriels et émeutes.
- En résumé : vue 3D plongeante à FOV étroit (effet quasi isométrique), déplacement borné
  autour du complexe, zoom fluide entre vue d'ensemble et pièce ciblée, caméra
  verrouillée pendant les événements.

### Gameplay

Boucle de gestion de prison avec services et événements :

- **Admissions** : les prisonniers arrivent par bus, passent à l'accueil, sont affectés
  à des cellules/secteurs ; ils génèrent de l'argent à l'entrée, par heure et en fin de
  peine, puis sont libérés/réformés.
- **Modules et zones** : cellules, secteurs, zones à construire et améliorer
  (réception, entrepôt, bureau, salle des gardes, laverie, cuisine, infirmerie, salle
  d'eau, salle de sport, parloir, générateur, pompe à eau…), chacun avec des
  installations payantes (lits, WC, douches, télévision, machines, tables, etc.) ;
  220 entrées `_NAME` (zones et installations) dans `EN_ZONES` (478 entrées au total).
- **Besoins et incidents** : faim, hygiène, divertissement, stress ; incidents
  (maladie, bagarres, émeutes) à gérer avec les gardes ; bonus de soins et d'ordre.
- **Personnel** : gardes, cuisiniers, médecins, ouvriers, techniciens, superviseurs et
  **managers** (bonus de revenus et de temps) ; embauche, affectation, licenciement.
- **Méta-progression** : quêtes/tutoriel, offres et packs, cartes de prisonniers et de
  personnel (gacha commun/rare/épique/légendaire, upgrades), **Reform Pass** (passe de
  saison gratuit/pro/élite), événements saisonniers (Halloween, Noël, invasion…),
  **prestige** (départ vers une nouvelle prison avec bonus permanents), boutique de
  diamants, roue/cartes à dés, améliorations sans publicité.
- Rythme : production **idle** (revenus par heure, hors ligne, caisses à récolter) +
  objectifs courts (construire, embaucher, servir) + événements temporisés.

## 3. Lumber Inc (AppQuantum)

### Style graphique

- **Cartoon low-poly / vectoriel lumineux** : icône du jeu sur sol bleu cyan quadrillé,
  chariot élévateur jaune/orange et billes de bois chaudes ; décor ensoleillé, ciel bleu,
  sapins verts arrondis, nuages doux.
- **Personnages ronds et expressifs** : tête surdimensionnée, casque jaune, gilet orange,
  grands yeux, sourire ; style « toy » sans texture réaliste.
- **Couleurs complémentaires saturées** : bleu/cyan lumineux + orange/jaune chaud,
  verts tendres, touches violettes pour les raretés.
- **UI** : boutons **carrés arrondis brillants à bordure blanche** (fond orange, bleu,
  violet ou crème), icônes centrées, badges ronds, cadres de rareté (gris, bleu, violet,
  or), halos radiaux et rayons lumineux sur les récompenses, panneaux crème à coins
  arrondis, boutons d'action orange vif.
- Les atlas UI (`UI_Shared_Common`, `UI_Shared_GamePopups`, `UI_Shared_Misc`,
  `UI_Mixed_*`) confirment un système de composants unique : mêmes arrondis, mêmes
  bordures blanches, mêmes dégradés doux.

### Caméra

- Scène de menu/démarrage (`level0`) : caméra `Main Camera` **perspective FOV 56,5°**
  placée en `(-5.19, 9.55, 5.47)` (vue plongeante sur la scierie).
- Caméra d'interface : `UI Camera` **orthographique** (size 960). La caméra de jeu
  n'est pas présente dans l'APK de base ; les champs du composant
  `Lumber.WorldCamFeature.WorldCam` indiquent une **caméra orthographique**
  (déduction : `orthoSizeRange`, `TargetOrthoSize`, `CalculateOrthoSize`,
  `shadowDistanceRange`, `offsetRange`), pilotée ainsi :
  - champs `normalCam`, `focusCam`, `normalMove`, `focusMove`,
    `orthoSizeRange`, `shadowDistanceRange`, `offsetRange` ;
  - réglages `swipeSensitivity`, `upswipeSensitivity`, `pinchSensitivity`,
    `mobileZoomMult`, `zoomSmooth`, `moveSmooth`, `swipeSmooth` ;
  - méthodes `MoveTo`, `ZoomTo`, `OnFingerSwipe`, `OnFingerPinch`, `Focus`,
    `Unfocus`, `MoveFocus`, `CalculateOrthoSize`, `ScreenToWorldPos` ;
  - **focus automatique** sur un bâtiment/une machine quand une fiche ou un popup
    s'ouvre (`WorldCamFocusResolverMono_Sheet`, `OnSheetShown` / `OnSheetDismiss`),
    puis retour à la vue précédente à la fermeture (`unfocusInPlace`) ;
  - cadre borné (`ComputeViewableBounds`, `WorldCamBoundsRootMono`, `ClampOrMid`).
- **Modes de caméra** : `CameraMode` = `World`, `FirstPerson`, `Village`, `Minigame`
  (plus `UI` pour la cible), changés par `CameraBinder` ; `CameraBlender` fait un
  fondu entre deux caméras (`BlendTo`, `ToggleTarget`), `CameraExchange` bascule
  entre caméra UI et caméra monde, `CameraExtra` préserve le FOV horizontal selon le
  ratio d'écran (`PreserveHorizontalFov`, `KeepMinHorizontalFov`, `KeepMaxHorizontalFov`).
- En résumé : **caméra orthographique isométrique**, panoramique au glissement, zoom
  par pincement borné, zoom-focus temporaire sur l'élément sélectionné et retour doux,
  plus une caméra dédiée par mode de jeu.

### Gameplay

Boucle de scierie industrielle en 3D, très lisible de gauche à droite :

- **Forêt** : arbres de raretés différentes (cartes à collectionner pour débloquer des
  essences), **bûcherons** et **planteurs** embauchés (coût, vitesse, nombre), cycles
  de pousse/récolte.
- **Transport** : camions forestiers, grues, chariots élévateurs et tapis roulants ;
  groupes de véhicules améliorables (nombre, vitesse, capacité), endormis quand les
  stocks sont pleins (indicateur « Zzz »).
- **Machines (scierie)** : plusieurs machines et étapes de transformation ;
  améliorations de **durée de traitement** et de **revenu** (courbes de coût par niveau,
  évolutions), déblocage lié au prestige, **superviseurs** pour automatiser.
- **Stockage** : capacités par zone, risque de saturation qui bloque l'amont.
- **Ventes et commandes** : chariots de vente, **commandes** (slots, cooldowns, auto-
  commande, bonne affaire, saut de cooldown), récompenses en pièces et ressources.
- **Atelier et progression** : plans (blueprints) débloqués par collections/commandes
  d'atelier (verre, peinture, clous), coffres et **cartes** (commun/rare/épique/
  légendaire), **prestige** avec multiplicateur permanent, **village** (bâtiments à
  construire, revenus hors ligne), **Lumber Pass** (passe de saison), tirelire,
  quêtes publicitaires quotidiennes, missions V3, succès, gestionnaires.
- Rythme : production **idle** avec revenus hors ligne, objectifs d'embauche/construction,
  déblocages par paliers, événements et saisons.

## 4. Ce que le portage Godot fait déjà

| Point | Références | Godot actuel |
| --- | --- | --- |
| Projection | Perspective FOV 35° (Prison) / orthographique (Lumber) | **Orthographique** (`PROJECTION_ORTHOGONAL`, taille de vue 21 × zoom) |
| Angle | Vue plongeante quasi isométrique | **Isométrique vrai** : offset `(1, 1, -1)` normalisé → lacet 45°, plongée 35,264°, distance 44 |
| Pan | Glissement + Bornes + inertie | Clic droit/ZQSD + bornes + lissage exponentiel |
| Zoom | Pincement/molette borné, focus animé 0.5 s | Molette bornée **0.10–1.50** (défaut 1.0), focus pièce 0.86/0.66 et `focus_camera_on(point, zoom)` lissés |
| Focus pièce | Zoom caméra + fiche, retour à la fermeture | Clic pièce → zoom + décalage panneau → Échap recentre |
| Commandes | Emplacements + recharge + auto-commande (Lumber) | **Commandes express** : 2 emplacements, recharge 35 s, superviseur 5 000 € (+10 %, relance immédiate des commandes livrées ou expirées) |
| Hors ligne | Revenus idle plafonnés | Progression hors ligne calculée au chargement (plafond 4 h et 120 réparations ; 30 s minimum donnent au moins 1 réparation) |
| Méta | Cartes, passes, prestige, managers | 7 onglets, 11 pièces, formations, contrats, objectifs, météo/heure |
| Rétention / relance | Cadeaux quotidiens, popups de retour, boosts | Cadeau du jour 7 jours avec série (sauvegardé), popup « Bon retour ! » + boost ×2 offert, boost ×2 (60 s, recharge 180 s) |

## 5. Inspirations appliquées au projet Godot

1. **Caméra orthographique isométrique** (`scripts/shop_world.gd`) : passage en
   projection orthogonale (`PROJECTION_ORTHOGONAL`) avec axe `(1, 1, -1)` normalisé
   (lacet 45°, plongée 35,264°, distance 44), taille de vue `ISO_VIEW_HEIGHT = 21`,
   zoom 0,10–1,50 ; `focus_room`, `reset_camera` et `focus_camera_on(point, zoom)`
   utilisent le cadrage orthographique. La lecture des pièces et des personnages est
   ainsi franchement isométrique, comme Lumber Inc.
2. **Direction artistique claire et saturée** (`scripts/shop_world.gd`) :
   - ciel de jour plus bleu vif, soleil chaud renforcé, saturation 1,06 → 1,15 (≈ +8,5 %) ;
   - sols et murs de l'atelier éclaircis (bleu clair propre, plinthes blanches) ;
   - extérieur coloré : herbe verte, trottoirs clairs, route bleu-gris, bâtiments
     pastel (bleu, corail, menthe, violet, jaune), voitures déjà vives conservées ;
   - **sapins en cônes empilés** à la Lumber Inc à la place des arbres en boules,
     buissons plus verts ;
   - fond de démarrage et couleur de clear passés au bleu ciel.
3. **UI « candy »** (`scripts/hud.gd`) : palette bleu nuit plus profonde, accents
   cyan/orange vifs, panneaux à coins plus arrondis, **boutons à bordure épaisse (2 px)
   et coins arrondis 11 px**, bouton principal `AMÉLIORATIONS` en **orange vif à texte
   foncé** (contraste renforcé après audit), boutons d'action bleu vif, états actifs
   orange/vert, onglets et vitesse sélectionnés en orange.
4. **Gameplay — commandes express** (`scripts/game.gd`, `tests/smoke_test.gd`) :
   système inspiré des commandes à emplacements/cooldown/auto-
   commande de Lumber Inc et du superviseur de Prison Empire Tycoon.
   - **2 emplacements** : le 1er est actif dès le départ, le 2e s'ouvre avec la pièce
     **Bureau** ; chaque commande demande de réparer 3 à 10 appareils (selon le niveau
     de boutique) dans un délai de 150 s, avec récompense en argent, réputation et XP.
   - **Recharge** de 35 s après livraison ou expiration ; une commande expirée est
     remplacée par une nouvelle.
   - **Superviseur de commandes** (5 000 €, après le Bureau) : relance immédiate des
     commandes livrées ou expirées et **+10 %** de récompense.
   - Les réparations hors ligne font progresser les commandes ; l'état est sauvegardé
     (rétrocompatible : valeurs par défaut pour les anciennes sauvegardes) et affiché
     en tête de l'onglet **Contrats**.
   Pistes non implémentées (à arbitrer) : rareté de clients avec cartes à collectionner,
   événements saisonniers, prestige et passe de progression.
5. **Assets des APK copiés dans Godot** (`apk_local/` pour la galerie et `Godot/assets/apk_game/` pour la sélection du jeu, outil
   `_extraits/outils/extract_apk_assets.py`) : tous les assets extractibles des sept
   jeux Unity de référence (Prison Empire Tycoon, Idle Lumber Empire, Hotel Empire
   Tycoon, Idle Police Tycoon, Police Chief, Empire TV Tycoon et TV Empire Tycoon) sont
   copiés en PNG, GLB, audio OGG/MP3, polices TTF/OTF, animations brutes et icônes
   d'application (`icone.png`).
   - Prison Empire Tycoon : 1 920 sprites UI, 302 textures, 532 textes UI, 10 118 modèles GLB
     (4 873 115 triangles, 6 636 969 sommets, 132 matériaux, 8 Canvas, 522,3 Mo).
   - Idle Lumber Empire : 47 sprites UI, 68 textures, 7 textes, 13 maillages primitifs GLB,
     4 Canvas, 4,5 Mo ; le contenu de jeu Addressables reste distant (absent du XAPK).
   - Hotel Empire Tycoon : 785 sprites UI, 128 textures, 523 textes, 7 670 modèles GLB
     (1 393 473 triangles, 48 matériaux, 73 Canvas, 155,5 Mo).
   - Idle Police Tycoon : 516 sprites UI, 340 textures, 395 textes, 3 406 modèles GLB
     (1 456 203 triangles, 60 matériaux, 56 Canvas, 157,0 Mo).
   - Police Chief : 2 669 sprites UI, 1 427 textures, 2 309 textes, 1 494 modèles GLB
     (1 216 551 triangles, 273 matériaux, 1 072 Canvas, 415,5 Mo ; 3 186 bundles Android
     chargés ensemble pour résoudre les références croisées par nom de CAB).
   - Empire TV Tycoon (Unity Mono 5.5.0f3, fichiers `.split`) : 1 285 sprites UI
     recadrés depuis les atlas, 302 textures, 13 textes XML, 13 maillages primitifs GLB
     (3 710 triangles, 4 matériaux), 0 Canvas, 7,6 Mo.
   - TV Empire Tycoon (`data.unity3d` unique) : 473 sprites UI, 199 textures, 342 textes,
     3 540 modèles GLB (1 065 245 triangles, 49 matériaux, 54 Canvas, 144,1 Mo).
   - Interfaces : `ui/hierarchy.json` (Prison : 8 Canvas, 276 nœuds, 145 RectTransform ;
     Hotel : 73 Canvas, 10 132 nœuds ; Idle Police : 56 Canvas, 4 951 nœuds ; Police
     Chief : 1 072 Canvas, 43 642 nœuds ; TV Empire : 54 Canvas, 6 278 nœuds ; Empire TV
     Tycoon : 0 Canvas, JSON vide) et `ui/text/` (4 121 TextAssets : localisations XML,
     configs JSON, données Spine) ; 25 textures 0×0, 12 sprites transparents, 1 sprite
     illisible et 5 textures illisibles listés dans `skipped`.
   - Audio, polices, animations et icônes : 772 clips audio (766 OGG Vorbis + 6 MP3,
     70,1 Mo), 20 polices TTF/OTF (4,9 Mo), 2 538 `AnimationClip` brutes (142,1 Mo :
     909 Prison, 252 Hotel, 127 Idle Police, 847 Police Chief, 403 TV Empire) et
     7 icônes d'application `icone.png` (0,8 Mo : 512×512 pour Lumber et Hotel depuis
     l'`icon.png` du XAPK / `_apks/icon.png`, sources JPEG réencodées en PNG ; 192×192
     pour les cinq autres depuis `res/mipmap` ou `res/drawable`).
   - Import Godot validé : 37 514 `.import` (dont 772 audio, 20 polices et 7 icônes),
     0 erreur, cache `.godot/imported` ~982 Mo (75 666 fichiers) ignoré.
   - Galerie autonome : `Godot/scenes/ApkGallery.tscn` + `scripts/apk_gallery.gd`
     (7 jeux × 5 types : sélecteur de jeu + 2D/UI, modèles 3D, textes, interface et
     audio & polices ; recherche, pagination, aperçu 2D agrandi, aperçu 3D réel des GLB,
     aperçu des TextAssets en lecture seule, arborescence des interfaces chargée à la
     demande avec détail RectTransform et JSON, lecteur audio OGG/MP3 avec pause /
     reprise / arrêt et barre de progression, aperçu des polices TTF/OTF rendu par
     `FontFile.load_dynamic_font` ; test headless `tests/apk_gallery_test.gd`,
     122 vérifications, dont l'aperçu GLB et l'aperçu de sprite de TV Empire et
     l'onglet Audio & polices : 772 clips décodés, lecture OGG et MP3, pause / reprise /
     arrêt, barre de progression qui avance, 20 polices chargées avec aperçu).
   - Intégration dans le jeu principal `Main.tscn` (`scripts/apk_asset_library.gd`) :
     personnages GLB de Prison Empire Tycoon par rôle (gérant, techniciens H/F, caissiers
     H/F, clients, piétons ; rig chibi conservé pour le test de fumée, maillages
     masqués ; GLB animés par déformation procédurale `shaders/character_pose.gdshader` :
     pièces de bras repérées par `ApkAssetLibrary.arm_weighted_mesh` (masque UV2) et
     tournant en bloc autour de l'épaule avec pli au coude, marche avec pas et genoux,
     position assise, tapotement au travail, respiration),
     icônes du HUD (pièces, étoile, niveau, personnes, éclair, engrenage, cadeau,
     coche, mobilier, tables, missions, serveur, TV, casier, van, zones et gestion),
     5 pictogrammes d'onglets, 11 pictogrammes de pièce et fond de bouton bleu nuit
     `button_dark_blue` des lignes de menu, avec repli procédural automatique si un
     asset manque. Passe multi-jeux : Hotel Empire Tycoon, Idle Police Tycoon, Police
     Chief, TV Empire Tycoon et Empire TV Tycoon alimentent aussi les intérieurs
     (mobilier, labo, cartons, plantes, armoire d'armurerie, écrans muraux), les
     véhicules (sedan, taxi, berline de luxe, SUV, van, compacte), les pins et le
     panneau de bus ; préfixe `jeu:nom` dans `ApkAssetLibrary.ROOTS`, repli
     Kenney puis procédural ; personnages inchangés ; seul Lumber Inc reste inutilisé. Le décor 3D utilise des **vrais modèles 3D Kenney en CC0**
     (`scripts/kenney_asset_library.gd`, 80 GLB chargés sur les 81 de `Godot/assets/kenney/`,
     6 packs dont City Kit Suburban conservé mais non chargé : Nature Kit, Furniture Kit,
     City Kit Commercial, City Kit Roads, Car Kit, voir `assets/kenney/README.md`) : arbres, buissons, rochers et fleurs (Nature Kit),
     immeubles et tours proches de la skyline (City Kit Commercial), cônes et barrières
     de chantier (City Kit Roads), véhicules de circulation, de parking et de livraison
     (Car Kit), mobilier acheté et décor fixe des pièces
     (bibliothèques, bureaux, sièges, canapés, cuisine, lampadaires, tapis, plantes,
     cartons, corbeilles), avec palettes de matériaux remappées par nom. Les assets APK
     restent utilisés pour les personnages, le matériel et les décors de boutique et de
     labo : chaises `P08_visitroom_chair_lvl_01`, présentoirs d'outils
     `P07_workshop_lab_tools_lvl_05/08`, fenêtres `P08_reception_office_window_wall_01/02`,
     cadres et affiches, pots `P00_flowerpot_02`, vélos, palettes, fontaine
     `P08_reception_deco_fountain`, distributeur `P08_reception_decoration_vendingmachine`,
     étagère `P01_warehouse_shelving`, supercalculateur
     `P07_workshop_lab_supercomputer_lvl_03`, stations `P07_workshop_lab_science_lvl_09/10`,
     microscope, et comme repli du mobilier Kenney. Boutique, pièces débloquées, parkings et
     zone de livraison sont réaménagés (sols dallés, tapis, haies, herbe MultiMesh,
     mobilier urbain, abribus, marquages, chantier sur les parcelles verrouillées) ; le
     texte du HUD reste procédural et seul Lumber Inc reste sans asset utilisé dans le
     jeu principal. Les références `_extraits/` restent en complément.
6. **Enseignes, plaques et HUD à pictogrammes** (inspirations Prison Empire / Lumber) :
   - `scripts/shop_world.gd` : l'enseigne flottante « ELECTRO FIX » est remplacée par
     un panneau bleu nuit à cadre blanc, liseré orange et ampoules dorées, texte fixe
     lisible ; les pièces débloquées reçoivent une plaque vissée au mur nord ; les
     pièces verrouillées affichent un cadenas doré et un libellé compact au lieu de
     trois lignes de texte flottant ; tapis d'entrée bleu nuit/cyan/orange, fontaine
     à eau, corbeille et bandes de sécurité jaune/noir aux parkings ;
   - `scripts/hud.gd` : pictogrammes vectoriels dessinés (`HudGlyph`) devant l'argent
     (pièce €), la réputation (étoile), les clients (silhouettes) et le niveau
     (chevrons dorés), sans changer les libellés testés ;
   - `scripts/character_visual.gd` : personnages entièrement revus en **chibi** — grosse
     tête expressive (yeux avec reflets et clignement, sourcils, nez, sourire, joues),
     tenues et accessoires par rôle : gérant en polo orange, casquette à logo et badge ;
     techniciens en gilet haute visibilité, casque de chantier et ceinture à outils ;
     caissiers en tablier vert et casque micro ; clients et piétons variés (coiffures,
     chapeaux, lunettes, barbe, sacs, casques audio, jupes, sweats, imprimés).
7. **Enseigne compacte et lisibilité en isométrique** : l'enseigne « ELECTRO FIX »
   est réduite et surépaulée par deux poteaux au-dessus de l'auvent pour ne plus
   masquer le comptoir et les personnages ; les caissiers sont espacés de 0,84 unité
   derrière le comptoir.
8. **Laboratoire et Salle premium — établis repositionnés** (`scripts/content.gd`,
   `scripts/bench_visual.gd`) : après captures réelles, les établis 7 à 10
   (Laboratoire) sont espacés en 2×2 (2,6 unités en x, 2,3 en z) et rapprochés du
   centre de la pièce ; les établis 11 et 12 (Salle premium) sont espacés de 3,0
   unités et avancés dans la pièce. Les positions du mobilier sont regroupées dans
   `content.gd` (source unique) : « Zone propre » recentrée (0,0 ; -0,2), « Établi
   premium » en (-1,0 ; -0,6), « Microscope professionnel » en (-3,2 ; 0,6) pour
   qu'il ne soit plus caché derrière l'établi 11, « Poste de diagnostic » en
   (-4,8 ; 2,2) et « Oscilloscope » en (-4,9 ; -2,6). Les libellés d'établis
   flottent au-dessus du panneau arrière (0 ; 2,08 ; 0,28, 0,0036, police 30) pour
   ne plus recouvrir les techniciens dans les gros plans.
9. **Interface « candy » avancée** (`scripts/hud.gd`, inspirations Prison Empire
   Tycoon / Lumber Inc) :
   - barre supérieure en **pastilles de ressources** teintées (argent or, réputation
     menthe, niveau et clients cyan) avec bord coloré et coins arrondis, logo éclair
     orange à gauche ;
   - boutons **`BOOST ×2`** (vert prêt, or actif avec compte à rebours, gris en
     recharge) et **`CADEAU`** (or avec pastille rouge « ! » quand le cadeau est
     disponible, gris sinon) ;
   - **icônes vectorielles** sur chaque ligne du menu (`HudGlyph` : étoile, éclair,
     personnes, chevrons, engrenage, pièce ; tuile colorée par onglet, version grisée
     pour les lignes verrouillées) ;
   - carte objectif : étoile de titre, **récompense affichée** (« +150 € · +2 rép. »)
     et minuterie qui passe en rouge sous 30 s ; titre « COMMANDES » sur l'aide ;
   - popups modaux avec fond assombri : **« CADEAU DU JOUR »** (7 tuiles jour,
     icônes pièce/étoile/cadeau, récompenses, états « AUJOURD'HUI », « RÉCUPÉRÉ »,
     « À VENIR », bouton `RÉCUPÉRER` puis `DÉJÀ RÉCUPÉRÉ`) et **« BON RETOUR ! »**
     (butin doré, détails d'absence, encart « BONUS DE RETOUR » avec le boost ×2).
10. **Gameplay de rétention et de relance** (`scripts/game.gd`, inspirations des
    tycoons idle) :
    - **cadeau quotidien** sur 7 jours : 120 € / +1 rép. au jour 1 → 1 200 € / +6 rép.
      au jour 7, série conservée si le joueur revient le lendemain, remise à zéro
      après un jour manqué, boucle au 8e jour, horloge reculée refusée ; jour et série
      sauvegardés (jour UTC) ;
    - **boost ×2** pendant 60 s sur les réparations (temps d'établi) et l'accueil
      (intake, checkout), non cumulable, recharge de 180 s, non sauvegardé ;
    - **bonus de retour** : le résumé hors ligne (durée, réparations, contrats, argent,
      réputation, XP) est présenté dans le popup « Bon retour ! » ; les récompenses
      sont déjà créditées et `RÉCUPÉRER` (ou `Échap`) offre un boost ×2 de 60 s.
11. **Complexe unifié à la TV Empire Tycoon** (`scripts/content.gd`,
    `scripts/shop_world.gd`, `sculpta/room_shell.sculta`, `sculpta/room_locked.sculta`,
    `sculpta/map_ground.sculta`, `sculpta/tools/gen_greenery.py`) : les 8 pièces
    intérieures et les 3 parcelles extérieures sont collées sur une trame continue de
    modules 14 × 8 m (x −35..21, z −4..28, socle Sculta commun en trois blocs, coin
    nord-ouest laissé en pelouse). Rangées : z=0 parking 1 | livraison | atelier
    principal | Accueil ; z=8 parking 2 | Réserve | Laboratoire ; z=16 Salle
    d'exposition | Salle premium ; z=24 Bureau | Salle de pause. Plus d'allée piétonne,
    de jardinières, de lampadaires d'allée, de haie ni de tapis devant l'Accueil :
    l'allée de desserte est supprimée au profit d'une rampe unique devant les parkings
    et la livraison ; l'Accueil perd son entrée vitrée, son auvent et ses plantes
    extérieures (seule entrée : celle de l'atelier principal). Les pièces verrouillées
    deviennent des coques de chantier ouvertes jointives (dalle brute, murs bas,
    cadenas, libellé, cartons/barrière/cônes) au lieu de bâtiments fermés décalés.
    `room_shell` et `room_locked` tiennent strictement dans 14 × 8 m ; les établis 7 à
    12 suivent les pièces (x −3) ; zoom caméra maximal porté à 1,80 et capture 27
    cadrée à 1,68 pour montrer tout le complexe ; deux contrôles ajoutés au test de
    fumée (plan jointif et établis 1 à 12) ; caméras de capture et docs mis à jour.

## 6. Vérifications

- Import Godot : 0 erreur ; démarrage headless de `Main.tscn` : sortie 0.
- Passe **multi-jeux** : 48 GLB (18 Hotel Empire Tycoon, 17 Idle Police Tycoon, 8 TV
  Empire Tycoon, 5 Police Chief) et 25 nouveaux sprites (22 icônes et 3 affiches
  d'Empire TV Tycoon) réutilisés dans le HUD, les pièces, les véhicules et l'extérieur,
  avec repli vérifié (Kenney puis procédural, y compris le mobilier acheté) ; 6
  vérifications ajoutées au test de fumée (**273 vérifications, 0 échec**), import
  sortie 0, 66 captures Vulkan 1280×720 régénérées et contrôlées ; export sélectif à
  jour (200 GLB = 102 APK + 81 Kenney + 17 Sculta, 4 palettes, 26 sprites), exécutable
  non réexporté.
- Intégration APK : test de fumée **273 vérifications, 0 échec** et test galerie
  **77 vérifications, 0 échec** inchangés ; contrôle visuel Vulkan 1600×900 de la scène
  principale (personnages GLB des rôles, pièces verrouillées, icônes du
  HUD, menu, popup cadeau, popup « Bon retour ! ») ; animation des GLB contrôlée par
  planches de contact Vulkan (marche, travail, position assise) et en jeu (clients assis,
  gérant à l'établi, piéton) ; décor 3D refondu contrôlé par captures Vulkan 1600×900
  (boutique, rue, paysage, parcelles, pièces débloquées meublées, nuit) ; exécutable
  Windows réexporté en mode sélectif (135 GLB = 54 APK + 81 Kenney, 4 palettes, 9 sprites,
  environ 108 Mo, vérifié en headless).
- Passe **modèles 3D Kenney CC0** : 6 packs téléchargés sur kenney.nl (Nature, Furniture,
  City Commercial, City Suburban, City Roads, Car), 81 GLB gardés dans
  `Godot/assets/kenney/` (4,99 Mo) et 144 retirés ; `scripts/kenney_asset_library.gd`
  (échelle uniforme ou emprise imposée, palettes remappées, orientations vérifiées par
  rendu isolé) ; `scripts/apk_asset_library.gd` allégé (bâtiments, arbres, véhicules et
  véhicule APK retirés car remplacés). Contrôle visuel Vulkan 1600×900 : vue d'atelier
  jour/nuit, rue, skyline, parcelles verrouillées et débloquées, 7 pièces meublées,
  gros plans véhicules, aucun chevauchement ni façade à l'envers. Test de fumée
  **273 vérifications, 0 échec**, test galerie **77 vérifications, 0 échec**, démarrage
  headless de `Main.tscn` et de l'exécutable : sortie 0.
- Passe **Sculta (Sculpta)** : moteur 3D headless pour agents installé dans
  `tools/sculpta/` (release Windows v0.4.7, SHA-256 vérifié ; skill
  `.agents/skills/sculta/SKILL.md`), retenu comme base de toutes les générations 3D
  (`sculpta/README.md`, section de `AGENTS.md`). Premier modèle : présentoir vitré de la
  Salle d'exposition (`sculpta/showcase_pedestal.sculta` →
  `Godot/assets/sculpta/showcase_pedestal.glb`, 14 pièces étanches `WT=ok NM=0`,
  critique sans avertissement, 1,22 × 0,86 × 1,36 m) chargé par
  `scripts/sculpta_asset_library.gd` avec repli procédural. Contrôle visuel Vulkan
  1600×900 de la Salle d'exposition (écusson éclair et vitrine côté caméra) ; test de
  fumée **273 vérifications, 0 échec**, galerie **77 vérifications, 0 échec** ;
  exécutable réexporté (136 GLB = 54 APK + 81 Kenney + 1 Sculta, 4 palettes, 9 sprites,
  107 801 200 octets, headless sortie 0).
- Passe **complexe unifié** : `room_shell`, `room_locked`, `map_ground` et
  `map_greenery` réévalués en strict (`WT=ok NM=0`, sans `PART_INTERSECTION`), import
  Godot sortie 0, test de fumée **273 vérifications, 0 échec**, galerie **77
  vérifications, 0 échec**, captures Vulkan 1280×720 régénérées (**66 vues**, dont
  `27_grande_vue_complexe`, `33_parking_livraison`, `66_accueil_ensemble`) et vue sonde
  de l'état initial (coques de chantier) et du complexe complet. Le repli procédural
  sans GLB Sculta est aligné sur la même trame 14 × 8 : socle continu en trois blocs,
  parvis continu boutique/Accueil, rampe unique, coques `room_locked`/`room_shell`
  reproduites (`_build_locked_room_shell`, branche sans coque de `_build_room_node`,
  sans liseré) et parcelles jointives, sans bâtiment Kenney décalé ; contrôlé par sonde
  Vulkan (état initial verrouillé et complexe complet) et 3 vérifications de fumée.
- Test de fumée : **273 vérifications, 0 échec** (133 vérifications de base + 15 sur
  les commandes express + 8 vérifications caméra/personnages/placement + 18 de
  l'audit 1 + 12 de l'audit 2 + 3 sur le clic du corps des lignes du menu + 12 sur
  les animations + 22 sur le cadeau quotidien, le boost et le bonus de retour + 12
  sur les boutons et popups du HUD + 7 de l'audit 3 (comptabilité hors ligne
  complète, sauvegarde immédiate du cadeau, ancienne sauvegarde sans `daily_*` ou
  mal typée, décompte par `tick()`, filtre de focus clavier, Échap sur le bonus de
  retour) + 16 sur les transitions d'heure et de météo (fondu d'apparition et de
  disparition de la pluie et du brouillard, réactivation en plein fondu, nuit
  installée après le fondu, renversement d'heure en plein fondu, orage seul avec
  pluie implicite et éclair coupé net, chargement nuit + brouillard appliqué
  instantanément, réinitialisation instantanée en nouvelle partie) + 6 contrôles
  APK/plan des pièces et du complexe : empreinte de la vraie sauvegarde inchangée,
  sauvegarde imbriquée mal typée, niveau recalculé depuis l'XP, promotion sans perte
  des gains, hors ligne 20 s ignorées / 45 s utiles / plafond 120, établi en attente
  de caisse non réécrit, commande express plafonnée au chargement, superviseur
  relançant immédiatement un emplacement en recharge, armement des achats de pièce,
  plan du complexe jointif (8 pièces intérieures en 2×4 et 3 parcelles collées au
  flanc ouest sur la trame 14 × 8), établis 1 à 12 dans leur pièce, clic sur le corps d'une ligne qui arme puis confirme sans débit avant confirmation,
  transition assis → marche progressive, traversée de la porte centrale sur 4 cibles
  et 2 sorties, orientation réelle et théorique des clients, lampes et voyants
  d'établi animés, arrêt des véhicules au feu rouge et redémarrage au vert, cadeau
  quotidien sur 7 jours — série, boucle, interruption, horloge reculée, sauvegarde et
  réinitialisation, ancienne sauvegarde sans champs `daily_*` ou mal typés —, boost ×2
  accélérant effectivement réparation et accueil, non cumulable, rechargé après
  180 s et décompté par `tick()`, résumé hors ligne égal aux gains réellement
  crédités (commandes express incluses, part « Commandes et contrats » séparée),
  bonus de retour récupéré une seule fois, popups cadeau et bon retour, boutons
  boost/cadeau et pastille, sauvegarde immédiate du cadeau, décor non focusable
  pendant un popup, fermeture par Échap (cadeau) et récupération par Échap (bonus de
  retour), réinitialisation en nouvelle partie) + 3 sur le repli procédural sans GLB
  Sculta (socle continu, parvis Accueil et rampe uniques présents ; 10 coques
  verrouillées et parcelles jointives dans 14 × 8 sans bâtiment décalé ; 8 coques
  débloquées strictement dans 14 × 8) + 6 contrôles multi-jeux (48 modèles préfixés
  chargés, préfixe inconnu ou modèle absent refusé, 24 icônes/4 sprites/11
  pictogrammes, pictogramme du panneau Réserve, décor des pièces et extérieur avec
  GLB des 4 jeux et 3 écrans Empire TV, repli Kenney d'un mobilier APK manquant avec
  2 chaises). Le test utilise son
  propre fichier `user://savegame_test.json` et ne touche jamais la sauvegarde réelle
  du joueur.
- Captures réelles Vulkan Forward+ portrait 720×1280 : **74 vues** dans
  `base référentielle/_extraits/electro_fix/isometrique/` (HUD portrait 720×1280 et vue
  isométrique, ambiances et météo (brouillard jour, crépuscule et nuit), gros plans,
  **les 3 paliers d'établi (Basique, Pro, Expert)**, **6 onglets du menu** : BOUTIQUE,
  ÉTABLIS, EMPLOYÉS, ÉQUIPEMENTS, CONTRATS, SYSTÈME, aide/vitesse, menu PARAMÈTRES
  minimaliste (normal et confirmation de réinitialisation), **page de niveau du rond
  d'expérience** et états armés avec
  barre `CONFIRMER` météo et licenciement, galerie studio des 20 personnages et 5 gros
  plans, boutique complète aménagée avec équipe et clients en jour, crépuscule et nuit
  pluvieuse, **les 11 panneaux de pièce** dont le panneau verrouillé et un module
  sélectionné, notifications, **popups cadeau du jour (disponible puis récupéré) et
  bonus de retour**, **Laboratoire et Salle premium avec les établis repositionnés**,
  menus en état complet : boutique, établis, employés, équipements, contrats et bas de
  SYSTÈME), générées par `tools/capture_screens.gd` (SubViewport portrait 720×1280
  autonome, sans script temporaire) avec sauvegarde dédiée `user://capture_save.json`
  nettoyée et installation atomique des captures ; l'outil échoue en sortie 1 si une
  étape de préparation ou une capture rate. Les 6 vues avant/après précédentes restent
  dans `electro_fix/{avant,apres}/`.
- Audit complet (captures + relecture simulation, interface, monde 3D, sauvegarde,
  parité Unity, documentation) : corrections appliquées — clients de la rangée nord
  tournés vers la pièce, employés face à leur établi ou au comptoir, piétons séparés
  des sapins, établis et personnages des salles annexes posés sur le sol (y = 0,11),
  chevauchements de mobilier corrigés, garantie rendue atteignable, libellés des
  bonus de pièce alignés sur les effets réels, bonus téléphone des caissiers actif,
  prérequis Formation PC ajouté au contrat Apple Corps, temps restant des contrats
  affiché, pluriels et virgule décimale dans l'interface, onglets alignés en grille,
  panneau de pièce non reconstruit chaque seconde, focus clavier conservé, sauvegarde
  `.bak` protégée et test de fumée isolé de la vraie sauvegarde.
- Deuxième audit complet (10 sous-agents d'analyse sur 61 captures et le code, puis
  62 captures finales) : corrections appliquées — établi en attente de caisse qui
  écrasait la réparation terminée et bloquait le client, promotion qui remettait les
  gains de niveau à zéro, membres des personnages tournés vers l'arrière, bonus de
  caisse ignoré sans caissier, clics perdus pendant la reconstruction du menu,
  contrastes insuffisants (texte blanc sur orange/bleu, boutons désactivés, lignes
  actives), lignes d'employés indistinctes et titres d'établis sans nom, panneau
  verrouillé « 0/0 » et marqueurs ASCII, achats de pièce en deux temps, textes
  (prix météo, « — EN COURS », « 600s », « Douze établis », plafonds de techniciens),
  barre de progression des commandes express, chargement express borné et relance
  immédiate par le superviseur, feux de circulation orientés et cycliques,
  véhicules et piétons sans chevauchement, sauvegarde durcie (validation imbriquée,
  niveau recalculé depuis l'XP, bornes, nettoyage des réparations orphelines ou en
  double, `.bak` invalide retiré, `.bak.tmp` supprimé par Nouvelle partie, hors
  ligne 30–79 s réparé), outil de captures isolé et bloquant en cas d'étape ratée,
  documentation corrigée (aménagements et achats de machines/recherches déjà
  présents dans Unity ou ajouts Godot selon le cas, écarts numériques documentés).
- Revue des animations (séquences d'images réelles Vulkan 1280×720 : poses, cycle de
  marche, travail, position assise, comptoir, attente, établi, rue sur un cycle
  complet de feux, orage, textes flottants et notifications) : corrections
  appliquées — clients bloqués en oscillation devant la porte d'entrée quand leur
  cible n'était pas dans l'axe (passage par les deux points de porte, constantes
  `DOOR_*` dans `content.gd`), clients de la file et du comptoir tournés vers le
  comptoir au lieu de l'extérieur, transitions de marche interpolées depuis la
  position assise ou le travail (plus de saut de membres), phase de marche
  réinitialisée au départ, bras en opposition de phase pendant le travail,
  respiration et clignements désynchronisés par personnage, position assise ajustée
  (jambes 1,18 rad), lampes et voyants d'établi animés (respiration, clignotement
  vert, pulsation dorée en fin de réparation), apparition des clients tournée vers la
  boutique, et véhicules qui ralentissent puis s'arrêtent avant le passage piéton au
  feu orange/rouge, gardent une distance de sécurité, redémarrent au vert et dont les
  roues tournent. Les 66 captures de référence ont été régénérées après ces
  corrections et la passe interface/gameplay tycoon.
- Passe interface et gameplay tycoon (inspirations Prison Empire Tycoon / Lumber
  Inc) : pastilles de ressources et logo éclair dans la barre supérieure, boutons
  `BOOST ×2` et `CADEAU` (pastille rouge), icônes vectorielles sur les lignes du menu,
  récompense d'objectif affichée et minuterie rouge sous 30 s, popups « CADEAU DU
  JOUR » (7 tuiles, série) et « BON RETOUR ! » (butin, détails, bonus), cadeau
  quotidien sauvegardé, boost ×2 effectif sur les réparations et l'accueil (recharge
  180 s), bonus de retour offrant le boost. Captures 01, 10, 11, 42, 51, 55, 56, 59,
  63, 64 et 65 contrôlées en 1280×720 réels.
- Audit 3 (passe interface/gameplay tycoon) : corrections appliquées — résumé
  « BON RETOUR ! » aligné sur les gains réellement crédités (commandes express et
  contrats inclus, ligne « Commandes et contrats »), sauvegarde immédiate du cadeau
  quotidien, décor rendu non focusable au clavier pendant un popup (`Tab`/`Entrée`),
  `Échap` sur le bonus de retour qui récupère le boost, garde d'ouverture du cadeau
  si le bonus de retour est visible, suppression du code mort (`_modal_open_kind`,
  panneaux membres inutiles, appels de rafraîchissement sans effet), palette
  `C_*` réutilisée dans `TAB_ICONS`, tests ajoutés (comptabilité hors ligne,
  ancienne sauvegarde sans `daily_*`, champs mal typés, `tick()` complet, focus,
  Échap, sauvegarde immédiate). Les 66 captures ont été régénérées après ces
  corrections (64 : ligne « Commandes et contrats »).
- Transitions d'heure et de météo : fondu de 0,6 s (smoothstep) sur le ciel, le
  soleil (couleur, énergie, rotation par quaternion), les lampes, les vitrines, les
  phares, l'éclairage intérieur et le brouillard ; la pluie et le brouillard fondent
  en apparition et en disparition (alpha et densité), avec reprise depuis les valeurs
  affichées si un changement arrive en plein fondu. Une nouvelle partie ou un
  chargement applique l'état sans fondu. Les attentes avant chaque capture après un
  changement laissent toujours les fondus se terminer : les 66 captures ont été
  contrôlées par une régénération
  temporaire sans erreur ; leurs états finaux (crépuscule, nuit, pluie, brouillard,
  orage) sont inchangés et les PNG du dépôt restent les références.

| Constat d'audit | Correction appliquée | Reste connu |
| --- | --- | --- |
| Clients nord dos au mur, employés face au mur | Orientation corrigée (vers la pièce, l'établi ou le comptoir) | — |
| Établis et personnages des annexes enfoncés | Sol des annexes à y = 0,11 pour les établis et les techniciens | — |
| Piétons dans les sapins | Sapins côté intérieur du trottoir, piétons côté bordure | — |
| Étagère/armoire et double plante qui se chevauchent | Positions corrigées dans `content.gd` | — |
| Bonus de pièce mal libellés | Textes alignés sur `_room_bonuses` | — |
| Garantie inatteignable | Seuils 3,4 / 3,3 (Unity : 3,1) | — |
| Bonus téléphone ignoré | `phone_bonus()` appliqué au téléphone et aux clients | — |
| Contrat Apple Corps sans prérequis | Formation PC ajoutée aux prérequis | — |
| `.bak` écrasé par un fichier principal corrompu | Rotation sûre, repli `.bak` puis `.tmp`, validation structurelle et imbriquée, `.bak` invalide retiré | Copies de secours en erreur : avertissement dans le journal, pas de test forcé |
| Test de fumée écrasant la vraie sauvegarde | Fichier `savegame_test.json` isolé | — |
| Interface reconstruite chaque seconde, focus perdu | Signature du panneau de pièce, focus clavier conservé | — |
| Pluriels, virgules, onglets mal alignés | `_plur`, `fmt_num`, grille 4 colonnes, espace avant `%` | — |
| Documentation inexacte (tailles, onglets, tests) | README, ANALYSE et LISEZ-MOI alignés | — |
| Monde 3D : brouillard au 1er rendu, orage sans pluie | Garde sur la 1re image, pluie forcée en orage | Anneaux sans test de profondeur, libellés coupés en haut, enseigne masquant des caissiers en gros plan, pluie visible dans les pièces sans toit |
| Employés traversant les murs au changement d'établi | Non corrigé | Déplacement en ligne droite documenté dans le README |
| Job terminé écrasé par une nouvelle réparation quand la caisse est occupée | Établi verrouillé tant que `bench_completed` attend la caisse | — |
| Promotion remettant vitesse, qualité et salaire à la base du rôle | Écarts de niveau conservés lors de la promotion | — |
| Mains et jambes tournées vers l'arrière, donut qui sautait | Signes des membres corrigés, décalage du donut limité à la position assise | Anneaux du donut sans test de profondeur |
| Bonus de caisse ignoré sans caissier | `_reception_duration` applique le bonus de la pièce et de la caisse | — |
| Clics perdus pendant la reconstruction du menu | Reconstruction suspendue tant que le bouton gauche est enfoncé | — |
| Contrastes faibles (texte blanc sur orange/bleu, boutons désactivés) | Orange avec texte foncé, bleu assombri, boutons désactivés éclaircis | — |
| Lignes d'employés identiques, titres d'établis sans nom, prix seuls sur lignes verrouillées | Numéro d'ordre (« Stagiaire n°1 »), titres complets, mention « Prix : … » | — |
| Panneau verrouillé « 0/0 », marqueurs ASCII, achats en un clic | Contenu verrouillé lisible, puces, confirmation en deux temps | — |
| Textes et plafonds incohérents (prix météo, « — EN COURS », « 600s », « Douze établis ») | Prix masqué hors météo, titres et pluriels corrigés, plafonds effectifs affichés | — |
| Clic sur le corps d'une ligne du menu sans effet (seul le bouton répondait) | Toute la carte de ligne arme puis confirme l'action (curseur main, lignes bloquées sans effet) | — |
| Progression express invisible, machines non capturées | Barre de progression dans la ligne active, capture 62 de l'onglet OUTILS | — |
| Feux statiques mal orientés, véhicules qui se rattrapent, piétons qui se chevauchent | Cycles vert/orange/rouge, orientations corrigées, vitesses et voies séparées | — |
| Sauvegarde peu validée, niveau non recalculé, hors ligne 30–79 s sans réparation | Validation imbriquée et bornes, niveau recalculé depuis l'XP, minimum 1 réparation | — |
| Clients bloqués en oscillation devant la porte d'entrée | Traversée par les deux points de porte (entrée et sortie), cible atteinte | — |
| Clients de la file et du comptoir dos au comptoir | Orientation PI vers le comptoir et la pièce ; sièges ouest -PI/2, nord 0 | — |
| Sauts de membres assis/travail → marche, bras en phase | Interpolation des membres et de la hauteur, phase réinitialisée, bras en opposition | — |
| Lampe et voyant d'établi figés | Respiration de la lampe, clignotement vert, pulsation dorée | — |
| Véhicules traversant le feu rouge, roues immobiles | Arrêt avant la ligne au rouge/orange, files avec distance de sécurité, redémarrage au vert, roues en rotation | — |
| Heure, météo et panneaux sans transition | Heure et météo : fondu de 0,6 s (ciel, soleil, lampes, intérieur, pluie, brouillard), reprise douce en cas de changement en plein fondu | Panneaux de pièce sans transition ; nouvelle partie et chargement instantanés |
| Résumé « Bon retour ! » incomplet (commandes/contrats exclus) | Totaux calculés avant/après la boucle hors ligne, ligne « Commandes et contrats » | — |
| Cadeau quotidien non sauvegardé immédiatement, popups non étanches au clavier | `save_game()` après réclamation, focus du décor désactivé pendant un popup, `Échap` sur le bonus de retour récupère le boost | Boost non sauvegardé ; fermer la fenêtre pendant le popup de retour laisse le boost non accordé |

## 7. Limites

- Les trois APK « tycoon » fournis (23 Mo) sont des wrappers Aptoide sans jeu, sans
  capture ni logique exploitable ; les vrais jeux (Hotel Empire Tycoon, Idle Police
  Tycoon, Police Chief, TV Empire Tycoon) ont été téléchargés en XAPK APKPure,
  décompilés et extraits ; Empire TV Tycoon vient d'un APK Aptoide décompilé et extrait.
- Les APK n'ont pas été lancés sur appareil/émulateur : VT-x est désactivé dans le
  BIOS de ce PC et QEMU en mode TCG plante (code 139). Une fois VT-x activé et le PC
  redémarré, lancer `emulator -avd tycoon_api30` (outils `emulator`, `adb`,
  `apk-install`, `apk-screenshot`, `scrcpy` dans le `PATH`).
- Les assets graphiques des sept jeux (Prison Empire Tycoon, Idle Lumber Empire, Hotel
  Empire Tycoon, Idle Police Tycoon, Police Chief, Empire TV Tycoon, TV Empire Tycoon)
  sont copiés dans `apk_local/` (dossier local ignoré par Git) pour la galerie ; la sélection utilisée par le jeu principal est versionnée dans `Godot/assets/apk_game/`.
  Ceux de Prison Empire Tycoon, Hotel Empire Tycoon, Idle Police Tycoon, Police Chief,
  TV Empire Tycoon et Empire TV Tycoon sont intégrés à `Main.tscn` : personnages GLB
  (Prison), HUD (icônes, onglets, pictogrammes de pièce, fond de bouton, affiches),
  mobilier et labo, cartons, plantes, véhicules, pins et panneau de bus (repli
  Kenney puis procédural si un fichier manque). Le reste du monde et le texte du HUD
  demeurent procéduraux ; seul Idle Lumber Empire n'est pas utilisé dans le jeu
  principal (tout reste consultable dans la galerie `ApkGallery.tscn`). Le contenu Addressables de Lumber Inc est distant ; prefabs UI,
  squelettes Spine, vidéos, scripts et pistes d'animation ne sont pas convertis (les
  `AnimationClip` sont copiées en données brutes, l'audio en OGG Vorbis/WAV et les
  polices en TTF/OTF) ; 25 textures 0×0, 12 sprites transparents, 1 sprite illisible et 5 textures
  illisibles sont listés dans `skipped`. Les GLB n'ont pas de
  squelette : `ApkAssetLibrary.arm_weighted_mesh` repère les pièces de chaque bras
  (maillages séparés d'un seul côté dans la zone des bras, 29 modèles) et inscrit leur
  masque dans UV2 ; `shaders/character_pose.gdshader` plie jambes, bras et tête autour
  de pivots fixes proportionnels à la taille du maillage : chaque pièce de bras tourne
  en bloc autour de l'épaule et le bas du bras se plie au coude sans étirer le buste
  (sans masque UV2, les bras restent à leur pose de repos ; marche à cadence calée sur la
  vitesse réelle, position assise, coudes écartés et mains qui tapotent au travail,
  attente avec regard tournant par la tête) et le rig porte le rebond, l'écrasement au
  pas et le roulis dans les virages ; la texture et les couleurs de sommets d'origine
  sont conservées. Si le shader manque, le GLB garde son matériau et une animation
  rigide.
- Les captures avec `tools/capture_screens.gd` nécessitent un rendu Vulkan disponible
  (SubViewport portrait 720×1280 indépendant de la taille de la fenêtre sur le bureau) ;
  les tests de fumée et le démarrage headless n'en dépendent pas.
- Les animations restent procédurales ; les séquences de contrôle ne sont pas
  conservées dans le dépôt. Les 74 captures de référence de
  `_extraits/electro_fix/isometrique/` intègrent le plan du complexe unifié, les
  coques de chantier, les 3 paliers d'établi, le menu PARAMÈTRES et la page de niveau
  (régénérées avec `tools/capture_screens.gd`, dont `66_accueil_ensemble`, les vues
  69 à 71, les paramètres 72 et 73 et la page de niveau 74).
- Les transitions d'heure et de météo durent 0,6 s (fondu) ; les panneaux de pièce
  restent sans transition et une nouvelle partie ou un chargement applique l'état
  immédiatement.
- Le cadeau quotidien suit le jour UTC ; le boost ×2 et sa recharge ne sont pas
  sauvegardés (réinitialisés au chargement) ; le bonus de retour n'apparaît qu'au
  chargement après 30 s d'absence minimum avec un établi actif, et son boost n'est
  accordé qu'à la récupération du popup (`RÉCUPÉRER` ou `Échap`) : fermer la fenêtre
  pendant le popup laisse le boost non accordé (les récompenses hors ligne sont déjà
  créditées). Les popups ne sont pas testés à d'autres tailles que 1280×720.
