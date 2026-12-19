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
  `datapack.unity3d`) avec **UnityPy** : 2 068 285 objets, 6 caméras, 262 textures,
  230 sprites dans le datapack et 1 689 sprites exportés du bundle de chargement (`data.unity3d`).
- **Lumber Inc** : XAPK décompressé (APK de base + `config.armeabi_v7a.apk`), métadonnées
  IL2CPP v39 décodées avec **REA** (28 646 types, 201 001 méthodes, 110 159 champs,
  28 720 littéraux, 142 images), inspection des données Unity avec UnityPy
  (202 fichiers, 429 498 objets, 247 textures, 784 sprites, 2 caméras).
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
| Hors ligne | Revenus idle plafonnés | Progression hors ligne calculée au chargement (plafond 4 h) |
| Méta | Cartes, passes, prestige, managers | 7 onglets, 11 pièces, formations, contrats, objectifs, météo/heure |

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
   et bordure clairs**, boutons d'action bleu vif, états actifs orange/vert, onglets
   et vitesse sélectionnés en orange.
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
5. **Assets extraits des APK** (`base référentielle/_extraits/`) : UnityPy a extrait
   61 icônes d'interface et les planches de textures de Prison Empire Tycoon, la
   planche et l'icône de Lumber Inc (voir `_extraits/LISEZ-MOI.md`). Ces images servent
   de référence visuelle uniquement.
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
   masquer le comptoir et les personnages ; les caissiers sont espacés de 0,72 unité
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

## 6. Vérifications

- Import Godot : 0 erreur ; démarrage headless de `Main.tscn` : sortie 0.
- Test de fumée : **156 vérifications, 0 échec** (133 vérifications de base + 15 sur
  les commandes express + 8 nouvelles vérifications : caméra orthographique isométrique — projection, axe,
  bornes de zoom min/max —, personnages chibi — complétude d'un client puis de
  chaque style : gérant, technicien H/F, caissier, client, piéton —, placement des
  établis 7 à 12 dans leur pièce avec espacement minimal, et mobilier du Laboratoire
  et de la Salle premium dans les murs sans chevauchement avec les établis).
- Captures réelles Vulkan Forward+ 1280×720 : **41 vues** dans
  `base référentielle/_extraits/electro_fix/isometrique/` (ambiances et météo en vue
  isométrique, gros plans, panneau de pièce, 6 onglets du menu (sur 7), galerie studio des
  20 personnages et 5 gros plans, boutique complète aménagée avec équipe et clients
  en jour, crépuscule et nuit pluvieuse, **Laboratoire et Salle premium avec les
  établis repositionnés** : 4 vues sans HUD et 2 panneaux de pièce), générées par
  `tools/capture_screens.gd` avec sauvegardes isolées. Les 6 vues avant/après
  précédentes restent dans `electro_fix/{avant,apres}/`.

## 7. Limites

- Les trois APK « tycoon » fournis sont des wrappers Aptoide sans jeu : aucune capture
  ni logique de jeu exploitable.
- Les APK n'ont pas été lancés sur appareil/émulateur : VT-x est désactivé dans le
  BIOS de ce PC et QEMU en mode TCG plante (code 139). Une fois VT-x activé et le PC
  redémarré, lancer `emulator -avd tycoon_api30` (outils `emulator`, `adb`,
  `apk-install`, `apk-screenshot`, `scrcpy` dans le `PATH`).
- Les assets graphiques des références n'ont pas été copiés dans `Godot/` : le style
  est traduit uniquement par la palette, les formes, les pictogrammes dessinés, les
  personnages procéduraux et la lumière du monde Godot.
- Les captures avec `tools/capture_screens.gd` nécessitent un rendu Vulkan disponible
  (fenêtre 1280×720) ; les tests de fumée et le démarrage headless n'en dépendent pas.
