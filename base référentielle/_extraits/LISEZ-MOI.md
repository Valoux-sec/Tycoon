# Extraits de référence et outils de test APK

Ce dossier rassemble les **références visuelles** extraites des APK de `base référentielle/`
et les **captures d'écran réelles** du jeu Godot (`Electro Fix`). Les images de ce
dossier servent d'inspiration ; tous les APK sont aussi **décompilés** (apktool, jadx,
Il2CppDumper, ILSpy) dans `base référentielle/_decompilation/` (voir
`_decompilation/LISEZ-MOI.md`). Depuis la copie demandée, **tous les assets extractibles des sept jeux Unity de
référence (Prison Empire Tycoon, Idle Lumber Empire, Hotel Empire Tycoon, Idle Police
Tycoon, Police Chief, Empire TV Tycoon et TV Empire Tycoon) sont aussi copiés dans `apk_local/` à la racine du dépôt (dossier local ignoré par Git)**
(interfaces et images 2D en PNG, textes et hiérarchies UI, modèles 3D en GLB,
manifestes et galerie `Godot/scenes/ApkGallery.tscn`). Le jeu principal `Main.tscn` utilise
une partie des assets de plusieurs jeux (Prison Empire Tycoon, TV Empire Tycoon, Hotel
Empire Tycoon, Idle Police Tycoon, Police Chief et Empire TV Tycoon : personnages GLB,
coques de pièces, props, icônes et fonds de bouton du HUD, avec repli procédural) ; voir
`Godot/CREDITS.md` pour la provenance et le risque juridique. La galerie montre tout le
catalogue copié.

## Contenu

| Chemin | Contenu |
| --- | --- |
| `prison_empire/contact.jpg` | Planche des principales textures de Prison Empire Tycoon (scènes 3D, personnages, bâtiments). |
| `prison_empire/ui_contact.jpg` | Planche des icônes d'interface (61 sprites). |
| `prison_empire/ui/` | Les 61 icônes d'interface extraites (PNG transparents). |
| `prison_empire/icone.png` | Icône d'application Android. |
| `prison_empire_live/` | **21 captures de jeu réelles** (2026-12-21, 557 × 1014) de Prison Empire Tycoon : tutoriel du Gardien, admissions, cellule 101 et ses équipements, construction, missions, employés, peaux, boutique, vue jour/nuit et autobus, planche `planche_contact.png`, palette `palette_couleurs.png` et notes `LISEZ-MOI.md`. |
| `lumber_inc/contact.png` | Planche des textures de Lumber Inc (XAPK). |
| `lumber_inc/icone.png` | Icône d'application (style isométrique cyan/bleu, machine orange). |
| `electro_fix/avant/` | Captures Godot 1280×720 **avant** les améliorations inspirées des assets (6 vues, historique). |
| `electro_fix/apres/` | Captures Godot 1280×720 **après** ces améliorations (6 vues, historique). |
| `electro_fix/isometrique/` | **74 captures Godot portrait 720×1280** de la version actuelle : HUD portrait 720×1280 (rond d'expérience, étoile de réputation, page NIVEAU) et vue isométrique orthographique, ambiances et météo (brouillard jour, crépuscule et nuit), **les 3 paliers d'établi (Basique, Pro, Expert)**, panneaux de pièce (dont verrouillé et module sélectionné), 6 onglets du menu (BOUTIQUE, ÉTABLIS, EMPLOYÉS, ÉQUIPEMENTS, CONTRATS, SYSTÈME), aide/vitesse et confirmations armées (météo, licenciement), galerie des 20 personnages (équipe, clients, piétons, gros plans), boutique complète aménagée (jour, crépuscule, nuit pluvieuse), les 11 panneaux de pièce, notifications, **popups cadeau du jour (disponible puis récupéré) et bonus de retour**, **Laboratoire et Salle premium avec les établis repositionnés**, menus en état complet (boutique, établis, employés, équipements, contrats, bas de SYSTÈME), **page NIVEAU**, plus plusieurs vues sans HUD (gros plans, galerie, boutique complète). |
| `outils/` | Scripts Python d'extraction UnityPy (sonde, planches, sprites, liste) et `extract_apk_assets.py` (extraction complète vers PNG + GLB + manifeste), `decompiler_apks_reference.py` ; binaires tiers `il2cppdumper/` (suivi) et `ilspycmd/` (non suivi, voir ci-dessous). |
| `../../apk_local/` (local, ignoré par Git) | **Assets copiés** : `prison_empire/` (1 920 sprites UI, 302 textures, 532 textes, 10 118 modèles GLB, 132 matériaux), `lumber_inc/` (47 sprites, 68 textures, 7 textes, 13 modèles), `hotel_empire_tycoon/` (785 sprites, 128 textures, 523 textes, 7 670 modèles GLB, 48 matériaux), `idle_police_tycoon/` (516 sprites, 340 textures, 395 textes, 3 406 modèles GLB, 60 matériaux), `police_chief/` (2 669 sprites, 1 427 textures, 2 309 textes, 1 494 modèles GLB, 273 matériaux), `empire_tv_tycoon/` (1 285 sprites, 302 textures, 13 textes, 13 modèles GLB, 4 matériaux) et `tv_empire_tycoon/` (473 sprites, 199 textures, 342 textes, 3 540 modèles GLB, 49 matériaux), avec 772 clips audio, 20 polices TTF/OTF, 2 538 animations brutes et 7 icônes d'application `icone.png`, leurs hiérarchies UI, `manifest.json` et `README.md`. |
| `../_decompilation/` | **Décompilation complète** de tous les APK/XAPK : `apktool/` (manifeste, ressources, smali, assets bruts), `jadx/sources/` (Java/Kotlin), `il2cpp/` (dump.cs, il2cpp.h, script.json, DummyDll), `mono/` (DLL + C# ILSpy pour Empire TV Tycoon) ; 521 571 fichiers, 8,24 Go (583 038 fichiers, 8,90 Go avec `empire-tv-tycoon_1.3_APTOIDE.apk/` et `faux-aptoide-games_1.23.4/`, absents de `_decompilation/` au 2026-12-22). Détail dans `../_decompilation/LISEZ-MOI.md`. |

**Outil tiers non suivi** : `outils/ilspycmd/` (~40 Mo, décompilateur .NET tiers) n'est plus suivi par Git (règle dans `.gitignore`) ; il reste dans le dossier de travail. Après un clone, le réinstaller s'il manque : `dotnet tool install ilspycmd --tool-path "base référentielle/_extraits/outils/ilspycmd"` (ou copier un binaire `ilspycmd.exe`). `decompiler_apks_reference.py` cherche `ilspycmd.exe` dans ce dossier puis dans le `PATH`.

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
  supérieure (rond d'expérience, étoile de réputation, diamant de niveau) ; tapis d'entrée bleu
  nuit/cyan/orange, fontaine à eau, corbeille et bandes de sécurité des parkings.
- **Passe interface et gameplay tycoon** (mêmes références) : barre supérieure avec
  **rond d'expérience** (page NIVEAU au clic), **étoile de réputation**, diamant de
  niveau et engrenage **PARAMÈTRES**, icônes vectorielles sur chaque ligne du menu,
  popups « CADEAU DU JOUR » (7 tuiles, série, `RÉCUPÉRER`) et « BON RETOUR ! »
  (butin, détails, bonus, ligne « Commandes et contrats »). Gameplay actuel : cadeau
  quotidien 7 jours sauvegardé immédiatement, bonus de retour hors ligne affichant les
  gains réellement crédités, sauvegarde immédiate des paramètres ; le boost ×2 et
  l'ancien onglet FORMATION ont été retirés (3 ressources, 6 onglets, pas de boost).
  Un décor non focusable au clavier reste attendu pendant un popup.
- **Transitions d'ambiance** : les changements d'heure (ciel, soleil, lampes,
  lumière intérieure) et de météo (clair, pluie, brouillard ou orage, un seul état à la
  fois) se font par un fondu de 0,6 s ; les 74 captures de référence montrent les états
  finaux.

## Copie des assets dans Godot

L'outil `outils/extract_apk_assets.py` relit les APK et écrit les formats utilisables
par Godot :

```bash
python "base référentielle/_extraits/outils/extract_apk_assets.py" prison \
  --apk "base référentielle/prison-empire-tycoon-mod_4.6.1-an1.com.apk" \
  --out "apk_local/prison_empire"
python "base référentielle/_extraits/outils/extract_apk_assets.py" lumber \
  --apk "base référentielle/Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk" \
  --out "apk_local/lumber_inc"
python "base référentielle/_extraits/outils/extract_apk_assets.py" hotel \
  --src "base référentielle/_decompilation/hotel-empire-tycoon_4.4.0_APKPure.xapk" \
  --out "apk_local/hotel_empire_tycoon"
python "base référentielle/_extraits/outils/extract_apk_assets.py" idlepolice \
  --src "base référentielle/_decompilation/idle-police-tycoon_1.3_APKPure.xapk" \
  --out "apk_local/idle_police_tycoon"
python "base référentielle/_extraits/outils/extract_apk_assets.py" policechief \
  --src "base référentielle/_decompilation/police-chief_0.1.259_APKPure.xapk" \
  --out "apk_local/police_chief"
python "base référentielle/_extraits/outils/extract_apk_assets.py" empiretv \
  --apk "base référentielle/empire-tv-tycoon_1.3_APTOIDE.apk" \
  --out "apk_local/empire_tv_tycoon"
python "base référentielle/_extraits/outils/extract_apk_assets.py" tvempire \
  --src "base référentielle/_decompilation/tv-empire-tycoon_1.29_APKPure.xapk" \
  --out "apk_local/tv_empire_tycoon"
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
- **Hotel Empire Tycoon** (XAPK APKPure décompilé dans
  `../_decompilation/hotel-empire-tycoon_4.4.0_APKPure.xapk/`, lu par `--src`) :
  785 sprites UI, 128 textures, 523 textes, 7 670 modèles GLB (1 393 473 triangles),
  48 matériaux, 73 Canvas (10 132 nœuds, 5 813 RectTransform, `data.unity3d` +
  `datapack.unity3d` du split `UnityDataAssetPack`). 5 textures 0×0 sans pixels
  (placeholders de polices) et 1 sprite transparent (`pixel_alpha`) dans `skipped` ;
  252 AnimationClips copiés en données brutes dans `animations/` (non décodés en
  pistes).
- **Idle Police Tycoon** (XAPK APKPure, `data.unity3d` unique) : 516 sprites UI,
  340 textures, 395 textes, 3 406 modèles GLB (1 456 203 triangles), 60 matériaux,
  56 Canvas (4 951 nœuds, 2 840 RectTransform) ; 2 textures 0×0 dans `skipped`.
- **Police Chief** (XAPK APKPure, 3 186 bundles `.bytes` de `assets/Bundles/Android/`
  chargés dans un même environnement UnityPy pour résoudre les références croisées par
  nom de CAB) : 2 669 sprites UI, 1 427 textures, 2 309 textes (dont données Spine),
  1 494 modèles GLB (1 216 551 triangles), 273 matériaux, 1 072 Canvas (43 642 nœuds,
  63 210 RectTransform, JSON compact d'environ 8 Mo) ; 5 textures non décodables ;
  189 clips audio (183 OGG + 6 MP3 `res/raw`) et 2 polices `assets/fonts` extraits,
  aucune vidéo.
- **Empire TV Tycoon** (APK Aptoide `empire-tv-tycoon_1.3_APTOIDE.apk`, Unity Mono
  5.5.0f3, lu par `--apk`) : 1 285 sprites UI (recadrés depuis les atlas avec
  `m_RD.textureRect`), 302 textures, 13 textes XML, 13 maillages primitifs GLB
  (3 710 triangles), 4 matériaux, aucun Canvas ; 11 sprites transparents, 1 sprite
  illisible et 1 texture 0×0 dans `skipped`.
- **TV Empire Tycoon** (XAPK APKPure, `data.unity3d` unique) : 473 sprites UI,
  199 textures, 342 textes, 3 540 modèles GLB (1 065 245 triangles), 49 matériaux,
  54 Canvas (6 278 nœuds, 3 754 RectTransform) ; 7 textures 0×0 dans `skipped`.
- **Audio, polices et animations (tous les jeux)** : `audio/` contient 772 clips
  (766 `AudioClip` FSB5 décodés depuis les fichiers `.resource` puis convertis en OGG
  Vorbis avec `ffmpeg`, et 6 MP3 `res/raw` de Police Chief : 210 Prison, 116 Hotel,
  111 Idle Police, 189 Police Chief, 146 TV Empire ; aucun `AudioClip` pour Empire TV
  Tycoon et Lumber Inc). `fonts/` contient 20 polices TTF/OTF extraites des objets
  `Font` Unity (`m_FontData`, y compris Arial d'Empire TV Tycoon en Unity 5.5) ou de
  `assets/fonts/` (Police Chief). `animations/` contient 2 538 `AnimationClip` en
  données binaires brutes (909 Prison, 252 Hotel, 127 Idle Police, 847 Police Chief,
  403 TV Empire), non décodées en pistes : format Unity compressé. `icone.png` à la
  racine de chaque jeu contient l'icône d'application : 512×512 pour Lumber et Hotel
  (`icon.png` du XAPK, identique à `_apks/icon.png`, sources JPEG réencodées en PNG),
  192×192 pour les cinq autres depuis `res/mipmap` (ou `res/drawable` pour Empire TV).
  Détail par jeu dans `apk_local/README.md`.
- **Anciens faux APK Aptoide** : `hotel-empire-tycoon.apk`, `idle-police-tycoon.apk` et
  `police-chief.apk` étaient identiques (application Aptoide Games 1.23.4, SHA-256
  `65752217…`), pas des jeux. Ils sont rangés dans `../_faux_aptoide/` et décompilés une
  seule fois dans `../_decompilation/faux-aptoide-games_1.23.4/`. Les **vrais jeux** ont
  été téléchargés le 2026-12-20 depuis APKPure (XAPK), décompilés puis extraits :
  `hotel-empire-tycoon_4.4.0_APKPure.xapk` (Hotel Empire Tycoon, Codigames),
  `idle-police-tycoon_1.3_APKPure.xapk` (Idle Police Tycoon, Codigames) et
  `police-chief_0.1.259_APKPure.xapk` (Police Chief, VoyagerOne IE) ; leurs assets sont
  copiés dans `apk_local/` (voir ci-dessus).
- **Empire TV Tycoon (Aptoide, 2026-12-21)** : `empire-tv-tycoon_1.3_APTOIDE.apk`
  (`com.kalypsomedia.empiretv`, Vivid Games / Kalypso Media, 43 094 625 octets, MD5
  `fe54f715af4fdde1c5344480127f9cea`), téléchargé depuis le dépôt `catappult`
  d'Aptoide, puis décompilé dans `../_decompilation/empire-tv-tycoon_1.3_APTOIDE.apk/`
  (`apktool/`, `jadx/`, `mono/`). C'est un jeu Unity **Mono 5.5.0f3** : le code C# est
  décompilé par ILSpy dans `mono/sources/`. Ses assets sont extraits dans
  `apk_local/empire_tv_tycoon/` (voir ci-dessus).
- **TV Empire Tycoon - Idle Game (APKPure, 2026-12-21)** :
  `tv-empire-tycoon_1.29_APKPure.xapk` (`com.codigames.idle.tv.empire.tycoon`,
  Codigames, 214 763 415 octets, SHA-256 `4e97697a…`), téléchargé depuis APKPure puis
  décompilé dans `../_decompilation/tv-empire-tycoon_1.29_APKPure.xapk/` (`_apks/`,
  `apktool/`, `apktool_config_arm64_v8a/`, `jadx/`, `il2cpp/`). Jeu Unity IL2CPP v31.
  Ses assets sont extraits dans `apk_local/tv_empire_tycoon/` (voir ci-dessus).
- **Non converti lors de l'extraction UnityPy** : prefabs UI (seule la hiérarchie est
  exportée), `AnimationClip` décodées en pistes (les 2 538 clips sont copiés en
  données brutes dans `animations/`), squelettes Spine (Police Chief), corps de
  méthodes IL2CPP (les types, champs et signatures sont dans
  `../_decompilation/<apk>/il2cpp/dump.cs`), aucune vidéo (`VideoClip` absent des sept
  jeux ; `assets/meta.mp4`, identique dans cinq APK, n'est pas copié).
- **Import Godot** : le dataset local `apk_local/` n'est plus importé par Godot (la galerie lit les fichiers bruts) ; seuls les 159 fichiers de `Godot/assets/apk_game/` (sélection du jeu) sont importés (159 `.import`, 0 erreur).
- **Galerie Godot** : `godot --path Godot res://scenes/ApkGallery.tscn` (7 jeux ×
  5 types : sélecteur de jeu et sélecteur 2D/UI, modèles 3D, textes, interface,
  audio & polices ; recherche, pagination, aperçu 2D agrandi, aperçu 3D, aperçu des
  TextAssets en lecture seule, arborescence des interfaces chargée à la demande avec
  détail RectTransform/JSON, `Échap` pour fermer l'aperçu ; onglet Audio & polices :
  lecture OGG/MP3 avec pause, reprise, arrêt et barre de progression, aperçu des
  20 polices TTF/OTF). Test headless :
  `godot --headless --path Godot --script res://tests/apk_gallery_test.gd`
  (122 vérifications, dont l'aperçu GLB et l'aperçu de sprite de TV Empire et l'onglet
  Audio & polices). Détail dans `apk_local/README.md`.

## Décompilation complète des APK (`_decompilation/`)

Tous les fichiers de `base référentielle/` ont été décompilés dans
`base référentielle/_decompilation/<nom du fichier>/` :

- **apktool 3.0.3** : `AndroidManifest.xml`, `res/`, smali (`smali*`), copie de
  `assets/`, `lib/` et `original/`.
- **jadx 1.5.7** : code Java/Kotlin dans `jadx/sources/` (`--no-res`).
- **Il2CppDumper** (fork `c01ns` v108.0, .NET 8, copié dans `outils/il2cppdumper/`) :
  pour les six jeux Unity IL2CPP — Prison Empire Tycoon, Hotel Empire Tycoon, Idle
  Police Tycoon, Police Chief et TV Empire Tycoon (métadonnées IL2CPP v31) et Lumber
  Inc (v39) — écrit `dump.cs`, `il2cpp.h`, `script.json`, `stringliteral.json` et
  `DummyDll/`.
- **ILSpy** (`ilspycmd` 11.3.0.10298, dans `outils/ilspycmd/`, non suivi par Git) : pour Empire TV
  Tycoon (Unity Mono 5.5.0f3), extrait les DLL .NET de `assets/bin/Data/Managed/`
  (`mono/Managed/`) et décompile le code C# dans `mono/sources/`.

| Source | Sortie | Contenu clé |
| --- | --- | --- |
| `prison-empire-tycoon-mod_4.6.1-an1.com.apk` | `_decompilation/prison-empire-tycoon-mod_4.6.1-an1.com.apk/` | 65 270 `.smali` (12 dex), 38 127 `.java`, `dump.cs` 961 463 lignes, `DummyDll` 182 fichiers |
| `Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk` | `_decompilation/Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk/` | `_apks/` (APK de base + split `config.armeabi_v7a.apk`), 83 985 `.smali` (14 dex), 49 484 `.java`, `dump.cs` 1 699 271 lignes, `DummyDll` 143 fichiers |
| `hotel-empire-tycoon_4.4.0_APKPure.xapk` | `_decompilation/hotel-empire-tycoon_4.4.0_APKPure.xapk/` | `_apks/` (base + `UnityDataAssetPack` + `config.arm64_v8a`), 46 840 `.smali` (8 dex), 28 199 `.java`, `dump.cs` 991 411 lignes, `DummyDll` 205 fichiers |
| `idle-police-tycoon_1.3_APKPure.xapk` | `_decompilation/idle-police-tycoon_1.3_APKPure.xapk/` | `_apks/` (base + `config.arm64_v8a`), 50 114 `.smali` (6 dex), 29 478 `.java`, `dump.cs` 833 093 lignes, `DummyDll` 146 fichiers |
| `police-chief_0.1.259_APKPure.xapk` | `_decompilation/police-chief_0.1.259_APKPure.xapk/` | `_apks/` (base + `config.arm64_v8a`), 18 261 `.smali` (3 dex), 9 878 `.java`, `dump.cs` 757 252 lignes, `DummyDll` 93 fichiers |
| `empire-tv-tycoon_1.3_APTOIDE.apk` | `_decompilation/empire-tv-tycoon_1.3_APTOIDE.apk/` (absent de `_decompilation/` au 2026-12-22) | `apktool/` (54 `.smali`, 1 dex), 21 `.java`, 15 DLL (`mono/Managed/`) et 601 `.cs` ILSpy (`mono/sources/`, 4 projets) ; Unity Mono 5.5.0f3 ; APK dans `base référentielle/` et assets dans `apk_local/empire_tv_tycoon/` |
| `tv-empire-tycoon_1.29_APKPure.xapk` | `_decompilation/tv-empire-tycoon_1.29_APKPure.xapk/` | `_apks/` (base + `config.arm64_v8a`), 52 313 `.smali` (6 dex), 31 161 `.java`, `dump.cs` 827 552 lignes, `DummyDll` 145 fichiers |
| `_faux_aptoide/` (3 faux APK identiques) | `_decompilation/faux-aptoide-games_1.23.4/` (absent de `_decompilation/` au 2026-12-22) | 32 464 `.smali` (4 dex), 26 284 `.java` ; application Aptoide Games, pas Unity ; APK dans `base référentielle/_faux_aptoide/` |

Total présent : 521 571 fichiers, 8,24 Go (583 038 fichiers, 8,90 Go avec les deux dossiers retirés), plus les journaux dans `_decompilation/_journaux/`.
`dump.cs` donne les types, champs et signatures de méthodes ; les corps de méthodes
sont dans `libil2cpp.so` (scripts Ghidra fournis dans `outils/il2cppdumper/`). Pour
le jeu Unity Mono Empire TV Tycoon, le code C# est dans `mono/sources/`.

```bash
python "base référentielle/_extraits/outils/decompiler_apks_reference.py"
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --force
# Une seule cible : prison, lumber, hotel, idlepolice, policechief, empiretv, tvempire ou fauxaptoide
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only hotel
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only idlepolice
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only policechief
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only empiretv
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only tvempire
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only fauxaptoide
python "base référentielle/_extraits/outils/stats_decompilation.py"
```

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
| `dotnet` + `outils/il2cppdumper/Il2CppDumper.dll` | Il2CppDumper (fork `c01ns` v108.0, .NET 8) | Extraire types, champs, signatures et offsets IL2CPP depuis `libil2cpp.so` + `global-metadata.dat` (métadonnées 16 à 108, dont v31 et v39). Le binaire officiel Perfare 6.7.46 s'arrête à v31. |
| `outils/ilspycmd/` (non suivi par Git) | ILSpy (`ilspycmd` 11.3.0.10298, .NET, hors PATH) | Décompiler les DLL .NET des jeux Unity Mono en C# (utilisé pour Empire TV Tycoon). |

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

Outil : `Godot/tools/capture_screens.gd` (Vulkan réel, portrait 720×1280, **74 vues** :
HUD portrait et vue isométrique, jour, crépuscule, nuit, pluie, brouillard (jour,
crépuscule, nuit), orage, gros plans de jeu, **les 3 paliers d'établi (Basique, Pro,
Expert)**, panneaux de pièce dont le panneau verrouillé et un module
sélectionné, 6 onglets du menu (BOUTIQUE, ÉTABLIS, EMPLOYÉS, ÉQUIPEMENTS, CONTRATS,
SYSTÈME), page NIVEAU, aide/vitesse et états armés (barre `CONFIRMER` météo et licenciement),
galerie studio des 20 personnages (équipe, clients, piétons, tous ensemble), 5 gros
plans de personnages, boutique complète aménagée (jour, grande vue, équipe, caisse,
clients en attente, parkings), **les 11 panneaux de pièce**, notifications (toasts),
**popups cadeau du jour (disponible puis récupéré) et bonus de retour**,
**Laboratoire et Salle premium avec les établis repositionnés**, menus en état complet
(boutique, établis, employés, équipements, contrats, bas de SYSTÈME), avec plusieurs
vues sans HUD (gros plans, galerie, boutique complète). Il fonctionne seul, sans script
temporaire : `Main.tscn` tourne dans un `SubViewport` 720×1280 et chaque vue est lue
depuis ce rendu. Il écrit dans un fichier dédié `user://capture_save.json` supprimé au
début et à la fin (la vraie sauvegarde n'est jamais touchée ; `APPDATA` peut aussi être
isolé), prépare les 74 PNG dans un sous-dossier temporaire puis remplace les anciennes
captures numérotées du dossier de sortie seulement si tout a réussi, et s'arrête en
sortie 1 si une étape de préparation ou une capture échoue. Les 74 captures de la
version actuelle sont dans `electro_fix/isometrique/`.

```bash
# Git Bash, depuis la racine du projet. Le dossier de sortie doit être un chemin
# Windows (C:/...) : Godot sous Windows n'accepte pas les chemins /m/... de MSYS.
export APPDATA='C:\Users\valou\AppData\Local\Temp\godot_capture_appdata'
godot --path Godot --rendering-driver vulkan \
  --script res://tools/capture_screens.gd -- \
  "C:/chemin/Tycoon/base référentielle/_extraits/electro_fix/isometrique"
```

Remplacer `godot` par le chemin de l'exécutable Godot 4.8 si la commande n'est pas
dans le `PATH`. Les sauvegardes du dossier `APPDATA` isolé peuvent être supprimées
après les captures.
