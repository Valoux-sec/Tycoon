# Extraits de référence et outils de test APK

Ce dossier rassemble les **références visuelles** extraites des APK de `base référentielle/`
et les **captures d'écran réelles** du jeu Godot (`Electro Fix`). Les images de ce
dossier servent d'inspiration ; depuis la copie demandée, **tous les assets
extractibles des deux vrais jeux sont aussi copiés dans `Godot/assets/apk/`**
(interfaces et images 2D en PNG, textes et hiérarchies UI, modèles 3D en GLB,
manifestes et galerie `Godot/scenes/ApkGallery.tscn`). Le jeu principal `Main.tscn` utilise
désormais une partie de ces assets (personnages GLB, bâtiments des pièces intérieures
verrouillées, icônes et fond de bouton du HUD, avec repli procédural) ; la galerie montre
tout le catalogue copié.

## Contenu

| Chemin | Contenu |
| --- | --- |
| `prison_empire/contact.jpg` | Planche des principales textures de Prison Empire Tycoon (scènes 3D, personnages, bâtiments). |
| `prison_empire/ui_contact.jpg` | Planche des icônes d'interface (61 sprites). |
| `prison_empire/ui/` | Les 61 icônes d'interface extraites (PNG transparents). |
| `prison_empire/icone.png` | Icône d'application Android. |
| `lumber_inc/contact.png` | Planche des textures de Lumber Inc (XAPK). |
| `lumber_inc/icone.png` | Icône d'application (style isométrique cyan/bleu, machine orange). |
| `electro_fix/avant/` | Captures Godot 1280×720 **avant** les améliorations inspirées des assets (6 vues, historique). |
| `electro_fix/apres/` | Captures Godot 1280×720 **après** ces améliorations (6 vues, historique). |
| `electro_fix/isometrique/` | **65 captures Godot 1280×720** de la version actuelle : vue isométrique orthographique, ambiances et météo, 7 onglets du menu (OUTILS en haut, au milieu pour les machines, et en bas) et confirmation armée, galerie des 20 personnages (équipe, clients, piétons, gros plans), boutique complète aménagée (jour, crépuscule, nuit pluvieuse), les 11 panneaux de pièce dont le panneau verrouillé, notifications, **popups cadeau du jour (disponible puis récupéré) et bonus de retour**, **Laboratoire et Salle premium avec les établis repositionnés**, menus en état complet (boutique, établis, employés, formation, contrats, bas de SYSTÈME) — 4 vues sans HUD + 2 panneaux de pièce. |
| `outils/` | Scripts Python d'extraction UnityPy (sonde, planches, sprites, liste) et `extract_apk_assets.py` (extraction complète vers PNG + GLB + manifeste). |
| `../../../Godot/assets/apk/` | **Assets copiés** : `prison_empire/` (1 920 sprites UI, 302 textures, 532 textes, 10 118 modèles GLB, 132 matériaux) et `lumber_inc/` (47 sprites, 68 textures, 7 textes, 13 modèles), leurs hiérarchies UI, `manifest.json` et `README.md`. |

### Ce qui a été retenu des références

- **Prison Empire Tycoon** : scènes 3D low-poly isométriques très lisibles, ouvriers
  chibi (casque, gilet, outils), boutons « candy » bleu nuit / orange / or, HUD chargé
  en pictogrammes, grandes enseignes de bâtiment.
- **Lumber Inc** : couleurs cyan/bleu saturées, orange industriel, bandes de sécurité
  jaune et noir, icône d'application nette et contrastée.
- **Traduction dans Godot** (`Godot/scripts/shop_world.gd`, `hud.gd`, `character_visual.gd`) :
  caméra **orthographique isométrique** (lacet 45°, plongée 35,26°) façon Lumber Inc ;
  personnages **chibi** retravaillés (grosse tête expressive, yeux avec reflets et
  clignement, coiffures, tenues et accessoires variés : gérant en polo orange et
  casquette, techniciens en gilet haute visibilité et casque de chantier, caissiers
  en tablier vert et casque micro, clients et piétons avec chapeaux, lunettes, barbe,
  sacs, casques audio) ; enseigne compacte bleu nuit à cadre blanc, liseré orange et
  ampoules dorées ; plaques de pièces vissées aux murs ; cadenas dorés et libellés
  compacts pour les pièces verrouillées ; pictogrammes vectoriels dans la barre
  supérieure (pièce €, étoile, clients, chevrons de niveau) ; tapis d'entrée bleu
  nuit/cyan/orange, fontaine à eau, corbeille et bandes de sécurité des parkings.
- **Passe interface et gameplay tycoon** (mêmes références) : barre supérieure en
  pastilles de ressources teintées avec logo éclair, icônes vectorielles sur chaque
  ligne du menu, récompense d'objectif affichée, boutons `BOOST ×2` et `CADEAU`
  (pastille rouge), popups « CADEAU DU JOUR » (7 tuiles, série, `RÉCUPÉRER`) et
  « BON RETOUR ! » (butin, détails, bonus, ligne « Commandes et contrats »).
  Gameplay : cadeau quotidien 7 jours sauvegardé immédiatement, boost ×2 (60 s,
  recharge 180 s) sur les réparations et l'accueil, bonus de retour hors ligne offrant
  le boost et affichant les gains réellement crédités ; décor non focusable au
  clavier pendant un popup.
- **Transitions d'ambiance** : les changements d'heure (ciel, soleil, lampes,
  lumière intérieure) et de météo (pluie, brouillard) se font par un fondu de 0,6 s ;
  les 65 captures de référence montrent les états finaux.

## Copie des assets dans Godot

L'outil `outils/extract_apk_assets.py` relit les APK et écrit les formats utilisables
par Godot :

```bash
python "base référentielle/_extraits/outils/extract_apk_assets.py" prison \
  --apk "base référentielle/prison-empire-tycoon-mod_4.6.1-an1.com.apk" \
  --out "Godot/assets/apk/prison_empire"
python "base référentielle/_extraits/outils/extract_apk_assets.py" lumber \
  --apk "base référentielle/Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk" \
  --out "Godot/assets/apk/lumber_inc"
```

- **Prison Empire Tycoon** : 1 920 sprites UI (`ui/sprites/`), 302 textures
  (`textures/`), 532 textes (`ui/text/`), 10 118 modèles GLB (`models/`, 4 873 115 triangles)
  et 132 matériaux, avec 8 Canvas / 276 nœuds / 145 RectTransform dans
  `ui/hierarchy.json` ; l'atlas `tx_prison_atlas` est référencé par les GLB.
  3 textures 0×0 sans pixels sont listées dans `skipped`.
- **Idle Lumber Empire** : 47 sprites UI, 68 textures, 7 textes, 13 maillages primitifs
  GLB, 4 Canvas techniques (27 nœuds, 538 RectTransform), 7 textures 0×0 dans `skipped`.
  Le contenu de jeu Addressables (7 720 entrées de catalogue vers
  `$$url$$/assets/addressables`) est téléchargé à la demande et absent du XAPK.
- **Faux APK** : `hotel-empire-tycoon.apk`, `idle-police-tycoon.apk` et
  `police-chief.apk` sont identiques (SHA-256 `65752217…`) et contiennent
  l'application Aptoide Games, pas un jeu : aucun asset de tycoon à copier.
- **Non converti** : prefabs UI (seule la hiérarchie est exportée), animations,
  squelettes, scripts IL2CPP, polices TTF, audio (clips FMOD illisibles sans le lecteur
  d'origine).
- **Import Godot** : 12 468 fichiers `.import` générés, 0 erreur (cache `.godot/imported`
  d'environ 337 Mo, ignoré par Git).
- **Galerie Godot** : `godot --path Godot res://scenes/ApkGallery.tscn` (8 onglets :
  images/textures, modèles 3D, textes et interfaces pour chaque jeu ; recherche,
  pagination, aperçu 2D agrandi, aperçu 3D, aperçu des TextAssets en lecture seule,
  arborescence des interfaces avec détail RectTransform/JSON, `Échap` pour fermer
  l'aperçu). Test headless : `godot --headless --path Godot --script
  res://tests/apk_gallery_test.gd` (37 vérifications). Détail dans
  `Godot/assets/apk/README.md`.

## Outils installés sur ce poste

Les lanceurs sont dans `C:\Users\valou\bin` (déjà dans le `PATH`), disponibles en
Git Bash (scripts sans extension) et en `cmd.exe` / PowerShell (fichiers `.cmd`) :

| Commande | Outil | Usage |
| --- | --- | --- |
| `apktool` / `apktool.cmd` | apktool 3.0.3 (`C:\tools\android-apktool`) | Décompiler / recompiler les ressources et le manifeste d'un APK. |
| `jadx` | jadx 1.5.7 (`C:\tools\jadx`) | Décompiler le bytecode Java/Kotlin (utile pour les wrappers et les couches hors Unity). |
| `aapt2` | Android build-tools 36.1.0 | Lire le manifeste, les permissions, les ressources (`aapt2 dump badging app.apk`). |
| `adb` | platform-tools | Installer un APK/XAPK, lister les appareils, capturer l'écran. |
| `emulator` | Émulateur Android 34.2.16 | Lancer l'AVD `tycoon_api30` (Android 11, x86_64, 720×1280). |
| `sdkmanager`, `avdmanager` | Android cmdline-tools | Gérer les paquets SDK et les AVD. |
| `scrcpy` | scrcpy 5.1 (`C:\tools\scrcpy`) | Miroir et contrôle d'un appareil ou d'un émulateur Android. |
| `apk-install` | Script maison | `apk-install fichier.apk` ou `apk-install fichier.xapk` (installe tous les splits avec `adb install-multiple`). |
| `apk-screenshot` | Script maison | `apk-screenshot sortie.png` (capture via `adb exec-out screencap -p`). |
| `ffmpeg` | Déjà présent | Enregistrement vidéo, conversion, montage. |

Outils Python (Python 3.13, `C:\Python313`) : **UnityPy 1.25.4**, **Pillow 11.2.1**,
**pefile**, **capstone**, **minidump**. Scripts d'extraction fournis :
`outils/{probe_assets,make_contact,list_sprites,extract_sprites}.py`.

## Tester un APK

1. **Émulateur** (nécessite la virtualisation matérielle activée dans le BIOS/UEFI) :

   ```bash
   emulator -avd tycoon_api30
   # Dans un autre terminal :
   adb wait-for-device
   apk-install "base référentielle/Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk"
   # ou un APK simple :
   apk-install "base référentielle/prison-empire-tycoon-mod_4.6.1-an1.com.apk"
   apk-screenshot prison_01.png
   scrcpy --serial emulator-5554
   ```

   > **Limite de ce PC** : la virtualisation (VT-x/AMD-V) est désactivée dans le
   > micrologiciel. L'émulateur ne démarre pas (`Software CPU emulation is not
   > supported` puis plantage de QEMU en mode TCG). L'AVD et l'image système sont
   > installés et prêts : activer VT-x dans le BIOS, redémarrer, puis lancer
   > `emulator -avd tycoon_api30`.

2. **Appareil Android réel** : activer le débogage USB, brancher l'appareil, puis
   `adb devices`, `apk-install ...`, `scrcpy` et `apk-screenshot ...`.

3. **Sans appareil** : `aapt2 dump badging app.apk` et `apktool d app.apk -o dossier`
   inspectent le manifeste et les ressources ; `jadx app.apk -d dossier` pour le code.

## Extraire les assets Unity d'un APK

```bash
OUTILS="base référentielle/_extraits/outils"
python "$OUTILS/probe_assets.py" app.apk
python "$OUTILS/make_contact.py" app.apk dossier_sortie 40 128
python "$OUTILS/extract_sprites.py" app.apk dossier_sortie ".*" 256
```

Pour un XAPK, extraire l'archive et cibler l'APK de base (les bibliothèques ARM sont
dans un APK de configuration séparé).

## Captures d'écran du jeu Godot

Outil : `Godot/tools/capture_screens.gd` (Vulkan réel, 1280×720, **65 vues** :
jour, crépuscule, nuit, pluie, brouillard, orage, gros plans de jeu, panneaux de pièce
dont le panneau verrouillé, 7 onglets du menu (OUTILS en haut, au milieu pour les
machines, et en bas) et état armé (barre `CONFIRMER`), galerie studio des
20 personnages (équipe, clients, piétons, tous ensemble), 5 gros plans de
personnages, boutique complète aménagée (jour, grande vue, équipe, caisse, clients
en attente, parkings), **les 11 panneaux de pièce**, notifications (toasts),
**popups cadeau du jour (disponible puis récupéré) et bonus de retour**,
**Laboratoire et Salle premium avec les établis repositionnés**, menus en état complet
(boutique, établis, employés, formation, contrats, bas de SYSTÈME) — 4 vues sans HUD
et 2 panneaux de pièce). Il écrit dans un fichier dédié `user://capture_save.json`
et isole `APPDATA` pour ne pas toucher aux parties de l'utilisateur ; il s'arrête en
sortie 1 si une étape de préparation échoue. Les 65 captures de la version actuelle
sont dans `electro_fix/isometrique/` ; elles ont été régénérées après la revue des
animations (orientation des clients, traversée de la porte, position assise, établi,
circulation arrêtée aux feux) et la passe interface/gameplay tycoon (pastilles,
icônes de lignes, popups cadeau et bon retour).

```bash
# Git Bash, depuis la racine du projet. Le dossier de sortie doit être un chemin
# Windows (C:/...) : Godot sous Windows n'accepte pas les chemins /m/... de MSYS.
export APPDATA='C:\Users\valou\AppData\Local\Temp\godot_capture_appdata'
godot --path Godot --rendering-driver vulkan --resolution 1280x720 \
  --script res://tools/capture_screens.gd -- \
  "C:/chemin/Tycoon/base référentielle/_extraits/electro_fix/isometrique"
```

Remplacer `godot` par le chemin de l'exécutable Godot 4.8 si la commande n'est pas
dans le `PATH`. Les sauvegardes du dossier `APPDATA` isolé peuvent être supprimées
après les captures.
