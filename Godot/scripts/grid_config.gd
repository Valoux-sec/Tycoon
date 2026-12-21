class_name GridConfig
extends Resource
## Configuration propre à la GRILLE LOGIQUE de placement.
##
## La grille est une structure de données invisible. Elle ne lit JAMAIS les nœuds,
## maillages, tuiles, textures ou positions du carrelage décoratif du sol.
## Pour faire coïncider visuellement la grille avec un carrelage, régler uniquement
## `cell_size` et `grid_origin` dans `res://data/grid/grid_config.tres`.
## Attention : les objets placés sont sauvegardés en coordonnées de cellule relatives
## à `grid_origin` ; changer ces valeurs avec une sauvegarde existante décale leurs
## ancres. Réserver le changement à une nouvelle partie ou prévoir une migration.

const DEFAULT_CELL_SIZE := 1.0
## Coin de départ monde (x, z) de la cellule (0, 0) de la grille logique.
const DEFAULT_GRID_ORIGIN := Vector2(-35.0, -4.0)

## Taille d'une cellule en mètres. Doit rester strictement positive.
@export_range(0.1, 16.0, 0.05, "or_greater") var cell_size: float = DEFAULT_CELL_SIZE
## Position monde (x, z) du coin de départ de la grille (bord de la cellule 0, 0).
@export var grid_origin: Vector2 = DEFAULT_GRID_ORIGIN


func sanitized_cell_size() -> float:
	if not is_finite(cell_size) or cell_size <= 0.0:
		return DEFAULT_CELL_SIZE
	return maxf(0.1, cell_size)


func sanitized_origin() -> Vector2:
	if not is_finite(grid_origin.x) or not is_finite(grid_origin.y):
		return DEFAULT_GRID_ORIGIN
	return grid_origin
