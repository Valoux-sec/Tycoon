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

## Assets issus des APK commerciaux tiers (`assets/apk_game/`) — RISQUE JURIDIQUE

`assets/apk_game/` contient des modèles 3D, atlas de textures et sprites d'interface
extraits des jeux commerciaux suivants, sans licence ni autorisation de réutilisation
jointe :

| Dossier | Origine | GLB sur disque | GLB exportés | Remarque |
| --- | --- | ---: | ---: | --- |
| `assets/apk_game/empire_tv_tycoon/` | Empire TV Tycoon (Vivid Games / Kalypso Media, APK Aptoide) | 0 | 0 | 3 sprites UI |
| `assets/apk_game/hotel_empire_tycoon/` | Hotel Empire Tycoon (Codigames, XAPK APKPure) | 19 | 0 | 4 sprites UI, 1 atlas |
| `assets/apk_game/idle_police_tycoon/` | Idle Police Tycoon (Codigames, XAPK APKPure) | 17 | 0 | sprites UI, 1 atlas |
| `assets/apk_game/police_chief/` | Police Chief (VoyagerOne IE, XAPK APKPure) | 5 | 0 | 1 atlas |
| `assets/apk_game/prison_empire/` | Prison Empire Tycoon (APK) | 54 | 37 | 29 personnages `ch_*` + 8 props boutique/établi, sprites HUD, 2 atlas |
| `assets/apk_game/tv_empire_tycoon/` | TV Empire Tycoon (Codigames, XAPK APKPure) | 17 | 0 | 1 atlas |

- **Refonte 3D** : les 7 salles intérieures et tout l'extérieur n'utilisent plus aucun
  GLB APK (coque Sculta `room_shell.glb` + thèmes procéduraux, mobilier Sculta/Kenney).
  Sur 112 GLB sur disque, **37 seulement restent exportés** (29 personnages et 8 props
  de la boutique/établi), avec 40 sprites HUD et 6 atlas externes listés explicitement.
  Les 75 autres GLB (dont les 7 anciennes coques de salles) sont retirés de
  `export_presets.cfg` mais **conservés sur disque** ; aucun asset source n'a été supprimé.
- Ces fichiers restent nécessaires au runtime actuel (personnages, props de boutique,
  sprites HUD et atlas). **Leur retrait de l'export ou leur suppression du dépôt exige
  d'abord des assets originaux de remplacement, la mise à jour des tests et une
  validation explicite du propriétaire du projet.**
- Les atlas externes (`tx_prison_atlas.png`, `tx_prison_atlas_2.png`,
  `tx_tvempire_atlas.png`, `tx_atlas_hotelempire.png`, `tx_police_atlas.png`,
  `tex_police_nep_d.png`) sont désormais listés explicitement dans `export_files`.
- La provenance complète des extractions figure dans `base référentielle/_extraits/LISEZ-MOI.md`
  et `apk_local/README.md` (dossier local ignoré par Git).

## Audio et polices

- Aucun fichier audio ni police n'est versionné dans `Godot/` : le HUD utilise la police
  par défaut de Godot et le jeu n'embarque pas de bande-son. Les clips audio et polices
  extraits des APK restent uniquement dans `apk_local/` (local, ignoré par Git), hors jeu.
