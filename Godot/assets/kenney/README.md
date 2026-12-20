# Modèles 3D Kenney (CC0) du décor

Ce dossier contient les vrais modèles 3D low-poly du décor du jeu principal
(`Main.tscn`), téléchargés depuis [kenney.nl](https://kenney.nl) et copiés dans
`Godot/assets/kenney/`. Tous les packs Kenney sont publiés en **Creative Commons
Zero (CC0)** : chaque sous-dossier garde son `License.txt` d'origine.

## Packs utilisés

| Dossier | Pack Kenney | GLB gardés | Taille GLB | Modèles |
| --- | --- | ---: | ---: | --- |
| `nature/` | Nature Kit | 32 | 0,31 Mo | arbres (`tree_*`), buissons (`plant_bush*`), fleurs (`flower_*`), rochers (`rock_large*`, `rock_small*`) |
| `furniture/` | Furniture Kit | 24 | 0,29 Mo | bibliothèques (`bookcase*`), bureaux (`desk`, `table`, `tableCloth`, `sideTable`, `tableCoffeeGlass`), sièges (`loungeSofa`, `loungeDesignSofa`, `chairDesk`), cuisine (`kitchenFridgeLarge`, `kitchenCabinet`, `kitchenCabinetDrawer`, `kitchenCoffeeMachine`), informatique (`computerScreen`, `computerKeyboard`), lampes (`lampRoundFloor`, `lampSquareFloor`), rangements (`cardboardBoxClosed/Open`, `trashcan`), décor (`pottedPlant`, `rugRounded`) |
| `commercial/` | City Kit Commercial | 14 | 2,72 Mo | immeubles et tours de la skyline (`building-b/c/f/i/j/k/l/m/n`, `building-skyscraper-a..e`) |
| `suburban/` | City Kit Suburban | 1 | 0,14 Mo | maison de la Salle de pause (`building-type-e`) |
| `roads/` | City Kit Roads | 2 | 0,02 Mo | chantier des parcelles (`construction-cone`, `construction-fence`) |
| `cars/` | Car Kit | 8 | 1,51 Mo | circulation et parkings (`sedan`, `taxi`, `hatchback-sports`, `suv`, `suv-luxury`, `van`, `delivery`, `ambulance`) |
| **Total** | 6 packs | **81** | **4,99 Mo** | |

Les kits `commercial`, `suburban`, `roads` et `cars` référencent une texture de palette
externe `Textures/colormap.png` (conservée avec son `.import` dans chaque pack) ; les
kits `nature` et `furniture` n'utilisent que des couleurs de matériaux.

Les 144 GLB téléchargés mais non utilisés par le jeu ont été retirés du dossier (et
de l'export) ; les packs complets restent téléchargeables sur kenney.nl.

## Utilisation dans le jeu

`scripts/kenney_asset_library.gd` (`KenneyLibrary`, préchargé par `shop_world.gd`)
charge les GLB, remappe les matériaux par nom et les met à l'échelle :

- `fitted(pack, nom, max_w, max_d, max_h, yaw)` : échelle uniforme, pieds au sol,
  centre x/z à l'origine, méta `model_size` (dimensions finales) ;
- `boxed(pack, nom, w, d, h, yaw)` : étirement imposé sur les trois axes (tapis, caisses) ;
- `vehicle_model(kind, height_scale, yaw = 90)` : voiture Kenney dont l'avant (+Z
  d'origine) pointe vers +X, roues au sol ; `height_scale` règle la garde au sol ;
- `room_building_layout(room_id)` : composition des bâtiments des pièces verrouillées
  (bâtiments City Kit Commercial / Suburban, façade au sud).

Rappels d'orientation vérifiés par rendu : les voitures regardent +Z (lacet 90° → avant
vers +X, même convention que les véhicules du jeu) ; les canapés, chaises, bureaux,
bibliothèques et le réfrigérateur ont leur face avant côté +Z (lacet 180° → face au
sud, côté caméra) ; les façades des bâtiments regardent aussi -Z après lacet 180°.

Palettes remappées par nom de matériau : nature (feuillages verts, `dirt` gris pierre,
fleurs colorées), furniture (bois brun clair, `carpet` bleu, `plant` vert, `lamp`
émissif).

Modèles Kenney utilisés dans `shop_world.gd` :

- **Extérieur** : arbres de trottoir et d'alignement (14 essences), buissons et haies,
  rochers, massifs de fleurs, jardinières, corbeilles, cônes et barrières de chantier.
- **Skyline** : 8 immeubles et tours proches (z ≈ 41) et 7 tours lointaines, à la
  place des boîtes procédurales.
- **Véhicules** : 6 véhicules de circulation (sedan, fourgon, van, taxi, compacte, SUV),
  parkings (van, sedan, SUV, ambulance, taxi, SUV de luxe) et fourgon de livraison, avec
  phares et feux arrière émissifs ajoutés.
- **Pièces verrouillées** : un ou plusieurs bâtiments Kenney par parcelle (Accueil,
  Bureau, Salle de pause, Laboratoire, Salle premium, Salle d'exposition, Réserve),
  libellé et cadenas doré au-dessus du toit.
- **Mobilier** : décor fixe et mobilier acheté des pièces (bibliothèques, bureaux,
  écran + clavier, chaise de bureau, canapés, table basse, table de pause, meuble et
  machine à café, réfrigérateur, lampadaires, tapis, plantes, cartons, corbeilles) ;
  les modèles Kenney ont un repli APK puis procédural si un fichier manque.

Les personnages (`ch_*.glb`), les chaises d'attente, le mur d'outils, les fenêtres, les
cadres, le distributeur, la fontaine, le présentoir de stockage, le microscope, le
supercalculateur et les stations scientifiques restent des assets de Prison Empire
Tycoon (voir `../apk/README.md`).

## Export

L'export sélectif (`Godot/export_presets.cfg`, `export_filter="resources"`) liste les
81 GLB Kenney et les 4 `Textures/colormap.png` utilisés. La liste des chemins réellement
demandés au runtime s'obtient avec `KenneyLibrary.requested_paths` (dictionnaire
chemin → nombre de chargements). Toute nouvelle utilisation d'un modèle Kenney doit
être ajoutée à `export_files`.
