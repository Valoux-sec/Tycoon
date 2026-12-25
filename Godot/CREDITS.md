# Crédits et provenance des assets

Ce document recense les ressources embarquées dans `Godot/` et leur statut juridique.
Il ne remplace pas une validation juridique : voir la section « Risque juridique » ci-dessous.

## Moteur

- **Godot Engine 4.8** — licence MIT (https://godotengine.org/license).

## Assets Kenney (CC0 1.0)

Les modèles 3D de `assets/kenney/` proviennent de Kenney (www.kenney.nl) et sont publiés
sous **Creative Commons Zero 1.0** (domaine public, usage personnel et commercial libre,
attribution non obligatoire mais appréciée).

| Dossier | Pack | Fichiers | Licence |
| --- | --- | ---: | --- |
| `assets/kenney/furniture/` | Furniture Kit 2.0 (20-10-2018) | 19 GLB | `assets/kenney/furniture/License.txt` (CC0 1.0) |
| `assets/kenney/nature/` | Nature Kit 2.1 (29-04-2020) | 18 GLB | `assets/kenney/nature/License.txt` (CC0 1.0) |

Les textes de licence d'origine sont conservés dans chaque dossier.

## Effets sonores

Les clics, les pièces et le dépôt du colis proviennent d'une prise originale
générée avec Sound pour ce jeu. Les trois effets ont été découpés, filtrés
et ajustés en volume avec de courts fondus. Le jeu utilise les fichiers
WAV mono à 24 kHz de `assets/audio/`.

## Assets Sculta (« sculpta »)

- Les 9 modèles GLB de `assets/sculpta/` (`map_shop`, `room_shell`, `room_locked`,
  `showcase_pedestal`, `premium_bench`, `vending_machine`, `waiting_chair`, `water_cooler`,
  `potted_plant`) sont générés pour ce projet avec l'outil local Sculta (`sculta-core 0.4.7`)
  depuis les recettes `.sculta` de `sculpta/` à la racine du dépôt.
- **Double graphie volontaire** (documentée dans `AGENTS.md`) : le moteur et le skill
  s'écrivent `sculta` (`.agents/skills/sculta/SKILL.md`, `tools/sculpta/sculta.exe`),
  tandis que les recettes et les GLB du jeu sont dans `sculpta/` et
  `Godot/assets/sculpta/`. Ne pas renommer ces dossiers.
- Les sources `.sculta` non exportées (`aframe_sign`, `bike_rack`, `lot_delivery`,
  `lot_parking`, `map_greenery`, `map_ground`, `map_skyline`, `map_street`) restent des
  sources de travail hors runtime.

## Illustrations d'interface

- Les 10 aperçus `assets/ui/room_previews/*.png` (720 × 300) sont générés pour ce projet
  par `tools/room_preview_gen.gd` à partir de la scène 3D du jeu.
- Les 11 pictogrammes de sol blancs `assets/ui/room_icons/room_*.png` (128 × 128,
  blanc sur transparent) sont générés pour ce projet par `tools/gen_room_icons.py`
  (procédural, bibliothèque standard Python uniquement).
- Les icônes, boutons, portraits et la main du tutoriel du HUD sont dessinés
  procéduralement par le jeu (`HudGlyph`, `HudPortrait`, `PointingHand`, `StyleBoxFlat`
  dans `scripts/hud_style.gd`) : aucune texture d'interface tierce n'est utilisée.

## Assets issus des APK commerciaux tiers (`assets/apk_game/`) — sources conservées, hors jeu

`assets/apk_game/` contient encore sur disque des modèles 3D, atlas de textures et sprites
extraits des jeux commerciaux suivants, sans licence ni autorisation de réutilisation
jointe. **Aucun de ces fichiers n'est exporté ni chargé par le jeu** depuis le remplacement complet :

| Dossier | Origine | GLB sur disque | GLB exportés | Remarque |
| --- | --- | ---: | ---: | --- |
| `assets/apk_game/empire_tv_tycoon/` | Empire TV Tycoon (Vivid Games / Kalypso Media, APK Aptoide) | 0 | 0 | 3 sprites UI, sources conservées |
| `assets/apk_game/hotel_empire_tycoon/` | Hotel Empire Tycoon (Codigames, XAPK APKPure) | 19 | 0 | 4 sprites UI, 1 atlas, sources conservées |
| `assets/apk_game/idle_police_tycoon/` | Idle Police Tycoon (Codigames, XAPK APKPure) | 17 | 0 | sprites UI, 1 atlas, sources conservées |
| `assets/apk_game/police_chief/` | Police Chief (VoyagerOne IE, XAPK APKPure) | 5 | 0 | 1 atlas, sources conservées |
| `assets/apk_game/prison_empire/` | Prison Empire Tycoon (APK) | 54 | 0 | 29 personnages `ch_*` et 8 anciens props sur disque (remplacés par `CharacterKit` et des modèles procéduraux/Sculta), sprites HUD et 2 atlas conservés |
| `assets/apk_game/tv_empire_tycoon/` | TV Empire Tycoon (Codigames, XAPK APKPure) | 17 | 0 | 1 atlas, sources conservées |

- **Remplacement complet (runtime et export)** : les 37 GLB (8 props de la boutique/établi et
  29 personnages `ch_*`), 40 sprites HUD et 6 atlas ne sont plus utilisés. Les 8 props sont
  remplacés par des modèles procéduraux originaux (racks d'outils muraux et d'établi, cadres,
  fenêtres, distributeur, chaise) et le distributeur Sculta ; les personnages par
  `CharacterKit` ; les sprites par les dessins vectoriels procéduraux du HUD et les
  11 pictogrammes de sol originaux `assets/ui/room_icons/` ; les atlas n'étaient référencés
  que par les GLB APK. La bibliothèque `scripts/apk_asset_library.gd` a été supprimée.
- **Sources conservées** : `export_presets.cfg` ne contient **aucune** entrée `assets/apk_game/`
  (129 entrées, 0 APK) ; les 112 GLB et 47 PNG restent néanmoins sur disque, non exportés.
  Aucun fichier source n'a été supprimé. **Ne pas supprimer `assets/apk_game/` sans
  validation explicite du propriétaire du projet.**
- La provenance complète des extractions figure dans `base référentielle/_extraits/LISEZ-MOI.md`
  et `apk_local/README.md` (dossier local ignoré par Git).

## Audio et polices

- Aucun fichier audio ni police n'est versionné dans `Godot/` : le HUD utilise la police
  par défaut de Godot et le jeu n'embarque pas de bande-son. Les clips audio et polices
  extraits des APK restent uniquement dans `apk_local/` (local, ignoré par Git), hors jeu.
