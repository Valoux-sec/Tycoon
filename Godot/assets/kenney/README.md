# Modèles 3D Kenney (CC0) du décor

Ce dossier contient les vrais modèles 3D low-poly du décor du jeu principal
(`Main.tscn`), téléchargés depuis [kenney.nl](https://kenney.nl) et copiés dans
`Godot/assets/kenney/`. Tous les packs Kenney sont publiés en **Creative Commons
Zero (CC0)** : chaque sous-dossier garde son `License.txt` d'origine.

## Packs utilisés

| Dossier | Pack Kenney | GLB gardés | Taille GLB | Modèles |
| --- | --- | ---: | ---: | --- |
| `nature/` | Nature Kit | 18 | 0,19 Mo | arbres (`tree_blocks`, `tree_default`, `tree_detailed`, `tree_fat`, `tree_oak`, `tree_oak_dark`, `tree_plateau`, `tree_thin`), buissons (`plant_bush*`), fleurs (`flower_*`) |
| `furniture/` | Furniture Kit | 19 | 0,26 Mo | bibliothèques (`bookcase*`), bureaux (`desk`, `table`, `tableCloth`, `tableCoffeeGlass`), sièges (`loungeSofa`, `loungeDesignSofa`, `chairDesk`), cuisine (`kitchenFridgeLarge`, `kitchenCabinet`, `kitchenCoffeeMachine`), informatique (`computerScreen`, `computerKeyboard`), rangements (`cardboardBoxClosed/Open`), décor (`pottedPlant`, `rugRounded`) |
| **Total** | 2 packs | **37** | **0,45 Mo** | |

Les GLB non utilisés par le jeu (packs complets `commercial`, `suburban`, `roads` et
`cars`, rochers et conifères du pack Nature, lampadaires, table d'appoint, corbeille
et tiroir de cuisine du pack Furniture) ont été retirés du dossier et de l'export ; les
packs complets restent téléchargeables sur kenney.nl. Les deux packs restants
n'utilisent que des couleurs de matériaux, sans texture de palette externe.

## Utilisation dans le jeu

`scripts/kenney_asset_library.gd` (`KenneyAssetLibrary`, préchargé par `shop_world.gd`)
charge les GLB, remappe les matériaux par nom et les met à l'échelle :

- `fitted(pack, nom, max_w, max_d, max_h, yaw)` : échelle uniforme, pieds au sol,
  centre x/z à l'origine, méta `model_size` (dimensions finales) ;
- `boxed(pack, nom, w, d, h, yaw)` : étirement imposé sur les trois axes (tapis, caisses).

Rappels d'orientation vérifiés par rendu : les canapés, chaises, bureaux,
bibliothèques et le réfrigérateur ont leur face avant côté +Z (lacet 180° → face au
sud, côté caméra).

Palettes remappées par nom de matériau : nature (feuillages verts, `dirt` gris pierre,
fleurs colorées), furniture (bois brun clair, `carpet` bleu, `plant` vert, `lamp`
émissif).

Modèles Kenney utilisés dans `shop_world.gd` :

- **Extérieur** : arbres d'alignement, buissons et haies, massifs de fleurs.
- **Mobilier** : décor fixe et mobilier acheté des pièces (bibliothèques, bureaux,
  écran + clavier, chaise de bureau, canapés, tables, meuble et machine à café,
  réfrigérateur, tapis, plante, cartons) ; repli procédural si un fichier manque.

Les personnages (`ch_*.glb`), les chaises d'attente, le mur d'outils, les fenêtres, les
cadres, le distributeur, la fontaine, le présentoir de stockage, le microscope, le
supercalculateur et les stations scientifiques restent des assets de Prison Empire
Tycoon (voir `../apk/README.md`).

## Export

L'export sélectif (`Godot/export_presets.cfg`, `export_filter="resources"`) liste les
37 GLB Kenney utilisés. La liste des chemins réellement demandés au runtime s'obtient
avec `KenneyAssetLibrary.requested_paths` (dictionnaire chemin → nombre de chargements).
Toute nouvelle utilisation d'un modèle Kenney doit être ajoutée à `export_files`.
