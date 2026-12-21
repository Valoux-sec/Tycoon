class_name BuildingData
extends Resource
## Configuration d'un bâtiment ou objet plaçable sur la grille.
## Aucune dimension du bâtiment n'est écrite en dur dans les scripts de placement :
## tout vient de cette ressource (.tres dans data/buildings/).

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
## Empreinte au sol en cases, avant rotation : largeur (X) x longueur (Z).
@export var width_cells: int = 1
@export var length_cells: int = 1
## Hauteur visuelle en mètres.
@export var height: float = 1.0
## Marge de sécurité en mètres autour de l'empreinte (objets, murs, voisins).
@export var safety_margin: float = 0.0
## Nombre minimal de cases vides entre ce bâtiment et un autre bâtiment placé.
@export var min_distance_cells: int = 0
## Rotations autorisées, par pas de 90° (0, 90, 180, 270).
@export var allowed_rotations: Array[int] = [0, 90, 180, 270]
## Types de zones où le bâtiment est constructible : "interior", "exterior".
@export var allowed_zones: Array[String] = ["interior"]
## Coût d'achat en euros.
@export var cost: float = 0.0
## Apparence : type de mobilier réutilisé par ShopWorld (plant, table, shelf, counter...).
@export var prop_type: String = "plant"
@export var prop_id: String = ""
@export var prop_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var prop_scale: Vector3 = Vector3.ONE
## Rotation visuelle locale du modèle avant application de la rotation de la grille.
@export var prop_yaw: float = 0.0


func normalized_rotation(rotation_deg: int) -> int:
	return posmod(rotation_deg, 360)


func is_quarter_turn(rotation_deg: int) -> bool:
	var r := normalized_rotation(rotation_deg)
	return r == 0 or r == 90 or r == 180 or r == 270


func rotation_allowed(rotation_deg: int) -> bool:
	return is_quarter_turn(rotation_deg) and allowed_rotations.has(normalized_rotation(rotation_deg))


func allows_zone(zone_type: String) -> bool:
	return allowed_zones.is_empty() or allowed_zones.has(zone_type)


func footprint_cells(rotation_deg: int) -> Vector2i:
	## Empreinte recalculée selon la rotation : 90° et 270° échangent largeur et longueur.
	var r := normalized_rotation(rotation_deg)
	var w := maxi(1, width_cells)
	var l := maxi(1, length_cells)
	if r == 90 or r == 270:
		return Vector2i(l, w)
	return Vector2i(w, l)


func footprint_rect(anchor: Vector2i, rotation_deg: int) -> Rect2i:
	return Rect2i(anchor, footprint_cells(rotation_deg))


func margin_cells(cell_size: float) -> int:
	## Marge de sécurité convertie en cases (arrondi supérieur, 0 si marge nulle).
	if safety_margin <= 0.0 or cell_size <= 0.0:
		return 0
	return int(ceil(safety_margin / cell_size - 0.00001))


func expanded_rect(anchor: Vector2i, rotation_deg: int, cell_size: float) -> Rect2i:
	return footprint_rect(anchor, rotation_deg).grow(margin_cells(cell_size))


func is_valid_config() -> bool:
	if id.strip_edges() == "" or display_name.strip_edges() == "":
		return false
	if width_cells < 1 or length_cells < 1:
		return false
	if height <= 0.0 or cost < 0.0 or safety_margin < 0.0 or min_distance_cells < 0:
		return false
	if allowed_rotations.is_empty():
		return false
	for r in allowed_rotations:
		if not is_quarter_turn(int(r)):
			return false
	return true


func footprint_text(rotation_deg: int = 0) -> String:
	var fp := footprint_cells(rotation_deg)
	return "%d×%d" % [fp.x, fp.y]


func allowed_zones_text() -> String:
	var has_interior := allowed_zones.has("interior")
	var has_exterior := allowed_zones.has("exterior")
	if has_interior and has_exterior:
		return "intérieur ou extérieur"
	if has_exterior:
		return "extérieur uniquement"
	return "intérieur uniquement"


func rotations_text() -> String:
	var parts: Array[String] = []
	for r in allowed_rotations:
		parts.append("%d°" % normalized_rotation(int(r)))
	return ", ".join(parts)
