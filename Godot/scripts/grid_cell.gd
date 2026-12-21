class_name GridCell
extends RefCounted
## Une case de la grille de placement.
## Contient sa position monde, sa taille, son état, son occupant et ses règles propres.

var coord: Vector2i = Vector2i.ZERO
var world_center: Vector3 = Vector3.ZERO
var size: float = 1.0
## "free", "occupied" ou "reserved".
var state: String = "free"
var occupant_id: String = ""
## "placed", "obstacle", "locked", "forbidden" ou "".
var occupant_kind: String = ""
var allowed_rotations: Array[int] = [0, 90, 180, 270]
var zone_id: String = ""
## "interior", "exterior" ou "".
var zone_type: String = ""
var floor_y: float = 0.0
var forbidden: bool = false
## Règles propres à la case (zone, type, verrouillage...).
var rules: Dictionary = {}


func is_free() -> bool:
	return state == "free"


func is_occupied() -> bool:
	return state == "occupied"


func is_reserved() -> bool:
	return state == "reserved"


func world_origin() -> Vector3:
	return Vector3(world_center.x - size * 0.5, world_center.y, world_center.z - size * 0.5)


func describe() -> String:
	if state == "free":
		return "libre"
	return "%s (%s)" % [state, occupant_id]
