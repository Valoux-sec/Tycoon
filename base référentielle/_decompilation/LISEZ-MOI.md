# Décompilation des APK de référence

Tous les fichiers APK et XAPK de `base référentielle/` sont décompilés ici :

- **apktool 3.0.3** : `AndroidManifest.xml`, ressources (`res/`), bytecode Dalvik en smali
  (`smali*/`), et copie brute de `assets/`, `lib/` et `original/`.
- **jadx 1.5.7** : code Java/Kotlin décompilé dans `jadx/sources/` (`--no-res`, les
  ressources sont déjà décodées par apktool).
- **Il2CppDumper** (fork `c01ns` v108.0, .NET 8, fourni dans
  `_extraits/outils/il2cppdumper/`) : pour les six jeux Unity IL2CPP, lit
  `libil2cpp.so` + `global-metadata.dat` et écrit `dump.cs`, `il2cpp.h`,
  `script.json`, `stringliteral.json` et `DummyDll/` dans `il2cpp/`.
- **ILSpy** (`ilspycmd` 11.3.0.10298, fourni dans `_extraits/outils/ilspycmd/`) :
  pour le jeu Unity Mono Empire TV Tycoon, décompile les DLL .NET de
  `assets/bin/Data/Managed/` en C# dans `mono/sources/` (`mono/Managed/` garde les
  DLL brutes).

Les assets Unity (sprites PNG, textures, textes, modèles GLB, audio OGG/WAV, polices
TTF/OTF, animations brutes) et les icônes d'application (`icone.png`, depuis
`res/mipmap`, `res/drawable` ou `_apks/icon.png`) restent convertis dans
`Godot/assets/apk/` (voir `_extraits/LISEZ-MOI.md` et `Godot/assets/apk/README.md`).

## Fichiers traités

| Fichier source | Application | Dossier | Taille |
| --- | --- | --- | ---: |
| `prison-empire-tycoon-mod_4.6.1-an1.com.apk` | Prison Empire Tycoon 4.6.1 (`com.codigames.idle.prison.empire.manager.tycoon`), Unity IL2CPP, métadonnées v31 | `prison-empire-tycoon-mod_4.6.1-an1.com.apk/` : `apktool/`, `jadx/`, `il2cpp/` | 106 068 fichiers, 1,58 Go |
| `Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk` | Lumber Inc 1.13.4 (`com.lumber.inc`), Unity IL2CPP, métadonnées v39 | `Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk/` : `_apks/`, `apktool/`, `apktool_config/`, `jadx/`, `il2cpp/` | 136 770 fichiers, 2,00 Go |
| `hotel-empire-tycoon_4.4.0_APKPure.xapk` | Hotel Empire Tycoon 4.4.0 (`com.codigames.hotel.empire.tycoon.idle.game`, Codigames), Unity IL2CPP, métadonnées v31 | `hotel-empire-tycoon_4.4.0_APKPure.xapk/` : `_apks/`, `apktool/`, `apktool_UnityDataAssetPack/`, `apktool_config_arm64_v8a/`, `jadx/`, `il2cpp/` | 77 754 fichiers, 1,30 Go |
| `idle-police-tycoon_1.3_APKPure.xapk` | Idle Police Tycoon 1.3 (`com.codigames.idle.police.department.tycoon.cop`, Codigames), Unity IL2CPP, métadonnées v31 | `idle-police-tycoon_1.3_APKPure.xapk/` : `_apks/`, `apktool/`, `apktool_config_arm64_v8a/`, `jadx/`, `il2cpp/` | 82 296 fichiers, 1,19 Go |
| `police-chief_0.1.259_APKPure.xapk` | Police Chief 0.1.259 (`com.slg.policewar`, VoyagerOne IE), Unity IL2CPP, métadonnées v31 | `police-chief_0.1.259_APKPure.xapk/` : `_apks/`, `apktool/`, `apktool_config_arm64_v8a/`, `jadx/`, `il2cpp/` | 32 430 fichiers, 0,95 Go |
| `empire-tv-tycoon_1.3_APTOIDE.apk` | Empire TV Tycoon 1.3 (`com.kalypsomedia.empiretv`, Vivid Games / Kalypso Media), Unity Mono 5.5.0f3 | dossier `empire-tv-tycoon_1.3_APTOIDE.apk/` (`apktool/`, `jadx/`, `mono/`) **absent de `_decompilation/` au 2026-12-22** ; l'APK reste dans `base référentielle/` et ses assets extraits dans `Godot/assets/apk/empire_tv_tycoon/` | — (1 119 fichiers, 0,22 Go à l'origine) |
| `tv-empire-tycoon_1.29_APKPure.xapk` | TV Empire Tycoon 1.29 (`com.codigames.idle.tv.empire.tycoon`, Codigames), Unity IL2CPP, métadonnées v31 | `tv-empire-tycoon_1.29_APKPure.xapk/` : `_apks/`, `apktool/`, `apktool_config_arm64_v8a/`, `jadx/`, `il2cpp/` | 86 253 fichiers, 1,22 Go |
| `_faux_aptoide/` (3 faux APK identiques, voir plus bas) | Aptoide Games 1.23.4 (`com.aptoide.android.aptoidegames`), application Java/Kotlin (pas Unity) | dossier `faux-aptoide-games_1.23.4/` (`apktool/`, `jadx/`) **absent de `_decompilation/` au 2026-12-22** ; les 3 APK restent dans `base référentielle/_faux_aptoide/` | — (60 348 fichiers, 0,43 Go à l'origine) |
| **Total présent dans `_decompilation/`** | | 6 dossiers de jeux | **521 571 fichiers, 8,24 Go** |

## Les vrais jeux téléchargés depuis APKPure (2026-12-20 et 2026-12-21)

Les trois fichiers `hotel-empire-tycoon.apk`, `idle-police-tycoon.apk` et
`police-chief.apk` d'origine étaient trois copies identiques de l'application
Aptoide Games 1.23.4 (SHA-256
`657522176b1c481645efea69d9d8c0ae1d13512cb392d3f0246447003d8cf0ec`), pas des jeux.
Ils ont été déplacés dans `base référentielle/_faux_aptoide/` avec une note
(`LISEZ-MOI.txt`) ; leur décompilation était `faux-aptoide-games_1.23.4/` (dossier absent de `_decompilation/` au 2026-12-22).

Les quatre vrais jeux ont été téléchargés depuis APKPure, au format XAPK (APK de
base + splits), avec `https://d.apkpure.com/b/XAPK/<package>?version=latest` : les
trois premiers le 2026-12-20, TV Empire Tycoon le 2026-12-21. Le 2026-12-21, cette
URL répond 403 (défi Cloudflare) avec un client sans User-Agent de navigateur ;
avec un User-Agent de navigateur, elle redirige vers `data.winudf.com` (fichier
`TV Empire Tycoon - Idle Game_1.29_APKPure.xapk`).

| Fichier enregistré | Jeu (libellé Android) | Package | Version | Taille du XAPK | SHA-256 du XAPK |
| --- | --- | --- | --- | ---: | --- |
| `hotel-empire-tycoon_4.4.0_APKPure.xapk` | Hotel Empire Tycoon (Codigames) | `com.codigames.hotel.empire.tycoon.idle.game` | 4.4.0 (code 105) | 232 750 453 octets | `6c776a61798af5413edca0197465d20169e2c6ad07603242355030788b387dcb` |
| `idle-police-tycoon_1.3_APKPure.xapk` | Idle Police Tycoon (Codigames) | `com.codigames.idle.police.department.tycoon.cop` | 1.3 (code 40) | 211 382 112 octets | `5de91b77a04b993f5369288ea3c190b59768d24d799bfe728c885d8dd481103d` |
| `police-chief_0.1.259_APKPure.xapk` | Police Chief (VoyagerOne IE) | `com.slg.policewar` | 0.1.259 (code 1259) | 283 798 325 octets | `83e19ff30dc4feeb4d2403ed21727e32829a2ce158dbcb1a1821ec40fff0e56b` |
| `tv-empire-tycoon_1.29_APKPure.xapk` | TV Empire Tycoon (Codigames) | `com.codigames.idle.tv.empire.tycoon` | 1.29 (code 50) | 214 763 415 octets | `4e97697aee1217ce98107f42dcf4bb526d65d6c48bfbe819aaeb5c36cdbcb9c2` |

Les quatre empreintes SHA-256 sont identiques à celles publiées par APKPure pour ces
versions. Le libellé et la version de chaque APK de base ont été relus avec
`aapt2 dump badging` (« Hotel Empire Tycoon », « Idle Police Tycoon », « Police
Chief », « TV Empire Tycoon »). Les quatre jeux sont des jeux Unity IL2CPP en
`arm64-v8a` uniquement (métadonnées IL2CPP v31).

## Empire TV Tycoon, téléchargé depuis Aptoide (2026-12-21)

**Empire TV Tycoon** (Vivid Games S.A. / Dreamsite Games, édité par Kalypso Media)
a été téléchargé le 2026-12-21 depuis l'API Aptoide v7
(`app/get?package_name=com.kalypsomedia.empiretv`), qui renvoie le lien direct de son
dépôt `catappult` :

- Fichier : `base référentielle/empire-tv-tycoon_1.3_APTOIDE.apk`
- Taille : 43 094 625 octets ; MD5 `fe54f715af4fdde1c5344480127f9cea` (identique à
  celui publié par Aptoide) ; SHA-256
  `f85f5a60f6c6fb2825b67b867f6d908691ab7b4798f7090ba999cae00ac6cae7`.
- URL : `https://pool.apk.aptoide.com/catappult/com-kalypsomedia-empiretv-3-77977435-fe54f715af4fdde1c5344480127f9cea.apk`
  (application Aptoide id 77977435, dépôt `catappult`, développeur VIVID GAMES S.A.).
- Libellé Android : « Empire TV Tycoon » (`aapt2 dump badging`) ; package
  `com.kalypsomedia.empiretv` ; version 1.3 (code 3) ; Android 4.0+ (minSdk 14,
  targetSdk 23) ; activité `com.unity3d.player.UnityPlayerActivity`.
- Signature : Dreamsite Games (Javier de Miguel, Madrid) ; classé `TRUSTED` par
  l'analyse Aptoide.

Ne pas confondre avec *TV Empire Tycoon - Idle Game* (Codigames, package
`com.codigames.idle.tv.empire.tycoon`, version 1.29) : sa page Aptoide existe mais
l'API Aptoide ne le renvoie pas dans le dépôt `catappult`. La recherche Aptoide
« empire tv » renvoie bien *Empire TV Tycoon* (`com.kalypsomedia.empiretv`).

## Détail par application

### Prison Empire Tycoon 4.6.1 (`prison-empire-tycoon-mod_4.6.1-an1.com.apk/`)

- `apktool/` : `AndroidManifest.xml`, `res/` (2 201 fichiers), 12 dex en smali
  (`smali/` + `smali_classes2..12`, 65 270 fichiers `.smali`), `assets/` (68 fichiers
  dont `bin/Data/data.unity3d`, `datapack.unity3d` et `global-metadata.dat`) et `lib/`
  (23 `.so`, dont `arm64-v8a/libil2cpp.so`).
- `jadx/sources/` : 38 127 fichiers `.java` (aucune ressource).
- `il2cpp/` : `dump.cs` (961 463 lignes, 33 Mo), `il2cpp.h` (85 Mo), `script.json`
  (88 Mo), `stringliteral.json` (1,8 Mo), `DummyDll/` (182 fichiers). Assemblages du
  jeu : `Assembly-CSharp`, `Prison`, `PrisonModules`, `Zenject`, `PlayMaker`, `DOTween`,
  `UniRx`, etc.

### Lumber Inc 1.13.4 (`Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk/`)

- `_apks/` : `com.lumber.inc.apk` (APK de base), `config.armeabi_v7a.apk` (split des
  bibliothèques natives), `manifest.json`, `icon.png`, extraits du XAPK.
- `apktool/` (APK de base) : `AndroidManifest.xml`, `res/` (2 545 fichiers), 14 dex en
  smali (83 985 fichiers `.smali`), `assets/` (371 fichiers dont
  `bin/Data/global-metadata.dat`). Aucune bibliothèque native ici.
- `apktool_config/` (split `config.armeabi_v7a.apk`) : `AndroidManifest.xml` et
  `lib/armeabi-v7a/` (24 `.so`, dont `libil2cpp.so` de 119,8 Mo et `libunity.so` de
  21,1 Mo).
- `jadx/sources/` : 49 484 fichiers `.java`.
- `il2cpp/` : `dump.cs` (1 699 271 lignes, 60,8 Mo), `il2cpp.h` (164 Mo), `script.json`
  (170 Mo), `stringliteral.json` (2,5 Mo), `DummyDll/` (143 fichiers).

### Hotel Empire Tycoon 4.4.0 (`hotel-empire-tycoon_4.4.0_APKPure.xapk/`)

- `_apks/` : `com.codigames.hotel.empire.tycoon.idle.game.apk` (APK de base, 85,6 Mo),
  `UnityDataAssetPack.apk` (split des données Unity, 112,4 Mo),
  `config.arm64_v8a.apk` (split des bibliothèques natives, 34,5 Mo), `manifest.json`,
  `icon.png`.
- `apktool/` (APK de base) : `AndroidManifest.xml`, `res/` (2 276 fichiers), 8 dex en
  smali (`smali/` + `smali_classes2..8`, 46 840 fichiers `.smali`), `assets/`
  (23 fichiers dont `bin/Data/data.unity3d` de 51,2 Mo et
  `bin/Data/Managed/Metadata/global-metadata.dat` de 15,5 Mo). Pas de `lib/` ici.
- `apktool_UnityDataAssetPack/` (split `UnityDataAssetPack.apk`) : `AndroidManifest.xml`,
  `assets/bin/Data/datapack.unity3d` (101,5 Mo) et ressources (16 fichiers au total).
- `apktool_config_arm64_v8a/` (split `config.arm64_v8a.apk`) : `AndroidManifest.xml` et
  `lib/arm64-v8a/` (22 `.so`, dont `libil2cpp.so` de 85,4 Mo et `libunity.so` de
  22,0 Mo).
- `jadx/sources/` : 28 199 fichiers `.java`.
- `il2cpp/` : `dump.cs` (991 411 lignes, 34,6 Mo), `il2cpp.h` (93,8 Mo), `script.json`
  (93,3 Mo), `stringliteral.json` (1,76 Mo), `DummyDll/` (205 fichiers, dont
  `Assembly-CSharp`, `Assembly-CSharp-firstpass`, `AstarPathfindingProject`,
  `ACTk.Runtime`, `AppsFlyer`).

### Idle Police Tycoon 1.3 (`idle-police-tycoon_1.3_APKPure.xapk/`)

- `_apks/` : `com.codigames.idle.police.department.tycoon.cop.apk` (APK de base,
  180,3 Mo), `config.arm64_v8a.apk` (split natif, 31,1 Mo), `manifest.json`.
- `apktool/` (APK de base) : `AndroidManifest.xml`, `res/` (2 333 fichiers), 6 dex en
  smali (`smali/` + `smali_classes2..6`, 50 114 fichiers `.smali`), `assets/`
  (35 fichiers dont `bin/Data/data.unity3d` de 102,7 Mo et
  `bin/Data/Managed/Metadata/global-metadata.dat` de 13,8 Mo). Pas de `lib/` ici.
- `apktool_config_arm64_v8a/` (split `config.arm64_v8a.apk`) : `AndroidManifest.xml` et
  `lib/arm64-v8a/` (22 `.so`, dont `libil2cpp.so` de 70,4 Mo et `libunity.so` de
  21,8 Mo).
- `jadx/sources/` : 29 478 fichiers `.java`.
- `il2cpp/` : `dump.cs` (833 093 lignes, 29,0 Mo), `il2cpp.h` (75,6 Mo), `script.json`
  (76,4 Mo), `stringliteral.json` (1,60 Mo), `DummyDll/` (146 fichiers, dont
  `Assembly-CSharp`, `Assembly-CSharp-firstpass`, `BaseGame`, `Audio`, `AntiCheat`).

### Police Chief 0.1.259 (`police-chief_0.1.259_APKPure.xapk/`)

- `_apks/` : `com.slg.policewar.apk` (APK de base, 148,1 Mo), `config.arm64_v8a.apk`
  (split natif, 135,7 Mo), `manifest.json`.
- `apktool/` (APK de base) : `AndroidManifest.xml`, `res/` (697 fichiers), 3 dex en
  smali (`smali/`, `smali_classes2/`, `smali_classes3/`, 18 261 fichiers `.smali`),
  `assets/` (3 366 fichiers, 147 Mo : `bin/Data/` avec
  `Managed/Metadata/global-metadata.dat` de 12,6 Mo, et les bundles du jeu
  `Bundles/Android/*.bytes` de 125 Mo). Pas de `data.unity3d` : les données Unity sont
  dans `bin/Data/` et les `Bundles/Android`.
- `apktool_config_arm64_v8a/` (split `config.arm64_v8a.apk`) : `AndroidManifest.xml` et
  `lib/arm64-v8a/` (14 `.so`, dont `libil2cpp.so` de 72,5 Mo, `libxinyoudi.so` de
  35,3 Mo, `libunity.so` de 21,0 Mo et `libtolua.so` de 1,7 Mo).
- `jadx/sources/` : 9 878 fichiers `.java`.
- `il2cpp/` : `dump.cs` (757 252 lignes, 26,7 Mo), `il2cpp.h` (65,0 Mo), `script.json`
  (75,4 Mo), `stringliteral.json` (2,07 Mo), `DummyDll/` (93 fichiers, dont
  `Assembly-CSharp`, `BehaviorDesigner.Runtime`, `DOTween`, `Coffee.UIParticle`).

### Empire TV Tycoon 1.3 (`empire-tv-tycoon_1.3_APTOIDE.apk/`) — dossier absent de `_decompilation/` au 2026-12-22

> Le dossier n'est plus présent dans `_decompilation/` ; le détail ci-dessous est conservé
> pour mémoire. L'APK `base référentielle/empire-tv-tycoon_1.3_APTOIDE.apk` et les assets
> extraits dans `Godot/assets/apk/empire_tv_tycoon/` restent disponibles.

- `apktool/` : `AndroidManifest.xml`, `res/` (11 fichiers), 54 fichiers `.smali`
  (1 dex, `classes.dex` de 62 564 octets), `assets/` (401 fichiers : les données
  Unity `assets/bin/Data/` avec les fichiers éclatés
  `sharedassets0.assets.split0..5`, `sharedassets1.assets.split0..70`,
  `sharedassets1.resource.split0..12`, `globalgamemanagers.assets.split0..8`,
  `level1.split0..1`, 279 fichiers `assets/bin/Data/<hash>` et `Managed/` avec
  15 DLL) et `lib/` (6 `.so` pour `armeabi-v7a` et `x86` : `libmono.so` et
  `libunity.so`, pas de `libil2cpp.so`).
- `jadx/sources/` : 21 fichiers `.java` (wrapper Android et `com.unity3d.player`,
  pas de code de jeu : celui-ci est en C# Mono).
- `mono/Managed/` : 15 DLL extraites de `assets/bin/Data/Managed/`
  (`Assembly-CSharp.dll`, `Assembly-CSharp-firstpass.dll`,
  `Assembly-UnityScript*.dll`, `UnityEngine*.dll`, `mscorlib.dll`, etc.).
- `mono/sources/` : code C# décompilé par ILSpy (4 projets) : `Assembly-CSharp/`
  (254 `.cs`), `Assembly-CSharp-firstpass/` (334 `.cs`), `Assembly-UnityScript/`
  (2 `.cs`) et `Assembly-UnityScript-firstpass/` (11 `.cs`).
- Moteur : Unity **5.5.0f3** Mono (pas de `global-metadata.dat` ni de dump
  Il2CppDumper) ; les données Unity sont en fichiers éclatés (build « split binary »).

### TV Empire Tycoon 1.29 (`tv-empire-tycoon_1.29_APKPure.xapk/`)

- `_apks/` : `com.codigames.idle.tv.empire.tycoon.apk` (APK de base, 183 872 874
  octets), `config.arm64_v8a.apk` (split natif, 30 886 129 octets) et `manifest.json`
  (version 1.29, code 50, minSdk 24, targetSdk 35). Pas de split
  `UnityDataAssetPack` : les données Unity sont dans l'APK de base.
- `apktool/` (APK de base) : `AndroidManifest.xml`, `res/` (2 403 fichiers), 6 dex en
  smali (`smali/` + `smali_classes2..6`, 52 313 fichiers `.smali`), `assets/`
  (35 fichiers dont `bin/Data/data.unity3d` de 95,7 Mo et
  `bin/Data/Managed/Metadata/global-metadata.dat` de 13,7 Mo). Pas de `lib/` ici.
- `apktool_config_arm64_v8a/` (split `config.arm64_v8a.apk`) : `AndroidManifest.xml`
  et `lib/arm64-v8a/` (dont `libil2cpp.so` et `libunity.so`).
- `jadx/sources/` : 31 161 fichiers `.java`.
- `il2cpp/` : `dump.cs` (827 552 lignes, 28,7 Mo), `il2cpp.h` (75,1 Mo), `script.json`
  (75,7 Mo), `stringliteral.json` (1,57 Mo), `DummyDll/` (145 fichiers).
- Moteur : Unity IL2CPP, métadonnées v31 ; activité de lancement
  `com.google.firebase.MessagingUnityPlayerActivity`.

### Aptoide Games 1.23.4, anciens faux APK (`faux-aptoide-games_1.23.4/`) — dossier absent de `_decompilation/` au 2026-12-22

> Le dossier n'est plus présent dans `_decompilation/` ; les trois APK identiques restent
> dans `base référentielle/_faux_aptoide/`. Le détail ci-dessous est conservé pour mémoire.

- Décompilation des trois fichiers identiques déplacés dans
  `base référentielle/_faux_aptoide/` (`hotel-empire-tycoon.apk`,
  `idle-police-tycoon.apk`, `police-chief.apk`).
- `apktool/` : `AndroidManifest.xml`, `res/` (1 330 fichiers), 4 dex en smali
  (32 464 fichiers `.smali`), `assets/` (26 fichiers), `lib/` (20 `.so` pour 4
  architectures). Pas de moteur Unity ni de `global-metadata.dat`.
- `jadx/sources/` : 26 284 fichiers `.java`.

## Journaux et limites

- Les journaux des outils sont dans `_journaux/` (un journal par étape et par outil :
  `prison_*`, `lumber_*`, `hotel_*`, `idle_police_*`, `police_chief_*`, `tv_empire_*`,
  `empiretv_*`, `aptoide_*`, `il2cpp_*`).
- **Jeux Unity IL2CPP** : le code C# du jeu n'est pas dans les fichiers `.dex` ; il est
  compilé en code natif dans `libil2cpp.so`. `jadx/sources/` ne contient donc que le
  wrapper Android et les SDK tiers (publicités, facturation, Firebase…). Le code du jeu
  est décrit par `il2cpp/dump.cs` (types, champs, signatures) et `il2cpp/script.json`
  (adresses pour Ghidra/IDA).
- **Erreurs jadx** : jadx signale 750 classes/méthodes non décompilées pour Prison
  Empire Tycoon, 459 pour Lumber Inc, 177 pour Hotel Empire Tycoon, 179 pour Idle
  Police Tycoon, 110 pour Police Chief, 183 pour TV Empire Tycoon et 250 pour Aptoide
  Games (code obfusqué, Kotlin avancé, erreurs internes de jadx) et retourne alors le
  code de sortie 3. À chaque méthode concernée, le fichier `.java` contient un
  `throw new UnsupportedOperationException("Method not decompiled: …")` (352 fichiers
  pour Aptoide Games, 263 pour Hotel Empire Tycoon, 203 pour Idle Police Tycoon, 223
  pour TV Empire Tycoon, 100 pour Police Chief). Le bytecode complet reste lisible dans
  les fichiers `.smali` d'apktool. Le script accepte le code 3 de jadx et vérifie que
  `jadx/sources/` existe.
- **Avertissement Il2CppDumper** : le dumper affiche
  `WARNING: find JNI_OnLoad` puis `ERROR: This file may be protected.` sur les six
  `libil2cpp.so`. Il trouve ensuite `CodeRegistration` et `MetadataRegistration` et
  termine le dump (`Done!`) : l'avertissement n'empêche pas le résultat.
- **Jeu Unity Mono (Empire TV Tycoon)** : pas de `libil2cpp.so` ni de
  `global-metadata.dat` ; le code C# du jeu est dans les DLL .NET de
  `assets/bin/Data/Managed/`, extraites dans `mono/Managed/` et décompilées par ILSpy
  dans `mono/sources/` (4 projets). Les données Unity sont en fichiers éclatés
  (`*.split0..N`, 279 fichiers `assets/bin/Data/<hash>`).
- **Versions de métadonnées** : Il2CppDumper officiel (Perfare 6.7.46) refuse les
  métadonnées v39 de Lumber Inc (`ERROR: Metadata file supplied is not a supported
  version[39]`). Le fork `c01ns` v108.0 copié dans `_extraits/outils/il2cppdumper/` lit
  v31 (Prison, Hotel, Idle Police, Police Chief, TV Empire Tycoon) et v39 (Lumber) ;
  il a été utilisé pour les six jeux IL2CPP.
- **`dump.cs` décrit les types, champs, propriétés et signatures de méthodes, pas le
  corps des méthodes** : le code compilé est dans `libil2cpp.so` (à analyser dans Ghidra
  avec `script.json` et les scripts `ghidra.py` de `_extraits/outils/il2cppdumper/`).
  Les quatre jeux APKPure récents (Hotel, Idle Police, Police Chief, TV Empire Tycoon)
  ont une seule architecture fournie (`arm64-v8a`) ; Lumber Inc lit la version
  `armeabi-v7a` de `libil2cpp.so` (le split fourni est en 32 bits) ; Prison Empire
  Tycoon lit la version `arm64-v8a`.
- **Lumber Inc** : le contenu de jeu Addressables est téléchargé à la demande et absent
  du XAPK (déjà noté dans `Godot/assets/apk/README.md`).
- **Splits des nouveaux XAPK** : chaque XAPK contient un APK de base et un ou deux
  splits (`config.arm64_v8a.apk` pour les quatre jeux Hotel, Idle Police, Police Chief
  et TV Empire Tycoon ; `UnityDataAssetPack.apk` en plus pour Hotel Empire Tycoon).
  Tous sont extraits dans `_apks/` et décompilés par apktool dans `apktool_<id>/` ;
  jadx et l'APK de base sont décompilés depuis l'APK de base.

## Refaire la décompilation

```bash
# Depuis la racine du projet (outils apktool, jadx et dotnet dans le PATH)
python "base référentielle/_extraits/outils/decompiler_apks_reference.py"
# Tout refaire :
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --force
# Une seule cible (prison, lumber, hotel, idlepolice, policechief, empiretv, tvempire ou fauxaptoide) :
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only hotel
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only idlepolice
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only policechief
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only empiretv
python "base référentielle/_extraits/outils/decompiler_apks_reference.py" --only tvempire
# Résumé des fichiers et tailles :
python "base référentielle/_extraits/outils/stats_decompilation.py"
```

Le script saute les étapes dont la sortie existe déjà (`apktool.yml`, `jadx/sources`,
`il2cpp/dump.cs`, `mono/sources/<assemblage>/*.csproj`, `_apks/manifest.json`) et
réécrit les journaux dans `_journaux/`.
