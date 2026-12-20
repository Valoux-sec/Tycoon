# Sculta (Sculpta) — génération 3D du projet

**Sculta est la base de toutes les générations 3D du projet** (décor, accessoires,
appareils, pièces sur mesure). On écrit une recette courte en Sculta-Pipe, on obtient
un maillage étanche vérifié (`WT=ok NM=0`), un GLB, un aperçu 4 vues PNG et un plan
coté SVG.

- Outil : [wrong-nebula/sculta](https://github.com/wrong-nebula/sculta) v0.4.7
  (nom d'origine « Forma » ; appelé « Sculpta » par l'utilisateur), licence
  GPL-3.0-or-later (binaire + `LICENSE` dans `tools/sculpta/`).
- Binaires locaux : `tools/sculpta/sculta.exe` (CLI) et `sculta-mcp.exe` (MCP stdio).
  Voir `tools/sculpta/README.md` (empreinte SHA-256 vérifiée, mise à jour).
- Skill agent : `.agents/skills/sculta/SKILL.md` ; référence rapide :
  `tools/sculpta/sculta.exe spec` (topics : `spec --topic deform|curves|uv|remesh|scene`).

## Règles de génération

1. **Source d'abord** : créer `sculpta/<nom>.sculta` (commentaires en français, pièces
   nommées, unités par défaut en mètres, Z-up, face avant vers −Y).
2. **Évaluer en strict** et exiger `WT=ok NM=0` sur chaque pièce, `--critique` sans
   avertissement (`INTERSECTING` = pièces qui s'emboîtent par erreur ; les contacts
   doivent être tangents, les pièces imbriquées volontairement évitées) :
   ```bash
   tools/sculpta/sculta.exe eval --strict --critique --scene \
     --out Godot/assets/sculpta/<nom>.glb \
     --render sculpta/<nom>.png --draw sculpta/<nom>.svg \
     sculpta/<nom>.sculta
   ```
   `--scene` est obligatoire pour exporter toutes les pièces nommées d'une assemblée
   (sinon seule la dernière est exportée). Les aides locales préfixées `_` restent
   hors de l'export.
3. **Dans Godot** : charger via `Godot/scripts/sculpta_asset_library.gd`
   (`SculptaAssetLibrary.fitted("<nom>", max_w, max_d, max_h, yaw)` : échelle
   uniforme, pieds au sol, centré, méta `model_size`), toujours avec le repli
   procédural existant si le GLB manque. La conversion glTF Z-up → Y-up place la face
   avant Sculta (−Y) vers +Z dans Godot : `yaw 180` la tourne vers la caméra (−Z).
4. **Export sélectif** : ajouter le GLB (`res://assets/sculpta/<nom>.glb`) et, si
   nouveau, le script à `export_files` dans `Godot/export_presets.cfg`.
5. **Vérifier** : capture Vulkan de la scène (orientation, échelle, matériaux), puis
   `tests/smoke_test.gd` (258 vérifications) et `tests/apk_gallery_test.gd`
   (37 vérifications) avec un APPDATA isolé, et démarrage headless de `Main.tscn`.
   `SculptaAssetLibrary.requested_paths` liste les GLB réellement demandés.

## Matériaux et conventions

- Matériaux PBR nommés par pièce : `mat("nom", color=(r,g,b), metallic=, roughness=,
  alpha=, emissive=, emissive_strength=, double_sided=)` ; couleurs sRGB.
- Palette du magasin : laque bleu nuit `(0.10, 0.15, 0.29)`, doré `(0.88, 0.68, 0.30)`
  métallique, perle `(0.90, 0.92, 0.95)`, verre `alpha=0.18` double face, écrans et
  lampes émissifs.
- Assemblage : pièces séparées (pas de fusion `add`) pour garder les matériaux et les
  noms ; les écarts et contacts se règlent par les dimensions exactes (`z0=`, `at=`).
- Échelle : modèle à sa taille réelle en mètres ; le jeu applique ensuite `fitted`
  (bornes `max_w`, `max_d`, `max_h`).

## Modèles générés

| Modèle | Source | GLB | Taille (m) | Pièces | Usage |
| --- | --- | --- | --- | ---: | --- |
| Présentoir vitré | `sculpta/showcase_pedestal.sculta` | `Godot/assets/sculpta/showcase_pedestal.glb` | 1,22 × 0,86 × 1,36 | 14 | Salle d'exposition (`showcase_pedestal`) : socle laqué, écusson éclair doré, vitrine de verre creuse, montants et cadre dorés, verrière lumineuse, tablette inclinée à écran émissif ; repli procédural dans `shop_world.gd`. |

Aperçus : `sculpta/showcase_pedestal.png` (4 vues studio) et
`sculpta/showcase_pedestal.svg` (plan coté). Pour remplacer l'aperçu par une capture
du jeu, relancer les tests et l'export Windows après chaque modification.
