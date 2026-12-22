class_name BuildingData
extends Resource
## Configuration d'un bâtiment ou objet plaçable sur la grille.
## Aucune dimension, cellule d'accès ou contrainte de zone n'est écrite en dur dans
## les scripts de placement : tout vient de cette ressource (.tres dans data/buildings/).

const FACADE_SIDES: Array[String] = ["north", "south", "east", "west"]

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
## Façade de l'objet à la rotation 0° : côté où se trouvent ses cellules d'accès
## ("north" = -Z, "south" = +Z, "east" = +X, "west" = -X).
@export var facade_side: String = "south"
## Cellules d'accès relatives à l'ancre avant rotation (coordonnées de cases, coin
## nord-ouest de l'empreinte à (0, 0)). Elles restent libres et sont tournées avec
## l'objet. Un objet sans cellule d'accès (décoration pure) laisse ce tableau vide.
@export var access_cells: Array[Vector2i] = []
## Contrainte de zone : si non vide, l'objet doit être placé dans l'une de ces zones
## (identifiants de pièce/parcelle). Vide = toutes les zones de allowed_zones.
@export var required_zone_ids: Array[String] = []
## Contrainte de proximité de l'entrée : distance de Manhattan maximale (en cases)
## entre l'empreinte et le point d'entrée de la zone. 0 = pas de limite.
@export var max_distance_from_entry_cells: int = 0


func normalized_rotation(rotation_deg: int) -> int:
	return posmod(rotation_deg, 360)


func is_quarter_turn(rotation_deg: int) -> bool:
	var r := normalized_rotation(rotation_deg)
	return r == 0 or r == 90 or r == 180 or r == 270


func rotation_allowed(rotation_deg: int) -> bool:
	return is_quarter_turn(rotation_deg) and allowed_rotations.has(normalized_rotation(rotation_deg))


func allows_zone(zone_type: String) -> bool:
	return allowed_zones.is_empty() or allowed_zones.has(zone_type)


func allows_zone_id(zone_id: String) -> bool:
	return required_zone_ids.is_empty() or required_zone_ids.has(zone_id)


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


func access_cells_for(anchor: Vector2i, rotation_deg: int) -> Array[Vector2i]:
	## Cellules d'accès tournées autour du centre de l'empreinte, puis exprimées
	## par rapport à l'ancre du rectangle tourné (même origine que footprint_rect).
	var out: Array[Vector2i] = []
	if access_cells.is_empty():
		return out
	var r := normalized_rotation(rotation_deg)
	var w := float(maxi(1, width_cells))
	var l := float(maxi(1, length_cells))
	var fp := footprint_cells(r)
	for local in access_cells:
		# Centre de la case d'accès relatif au centre de l'empreinte non tournée.
		var dx := float(local.x) + 0.5 - w * 0.5
		var dz := float(local.y) + 0.5 - l * 0.5
		var rx := dx
		var rz := dz
		match r:
			90:
				rx = dz
				rz = -dx
			180:
				rx = -dx
				rz = -dz
			270:
				rx = -dz
				rz = dx
		var cx := int(round(rx + float(fp.x) * 0.5 - 0.5))
		var cz := int(round(rz + float(fp.y) * 0.5 - 0.5))
		out.append(anchor + Vector2i(cx, cz))
	return out


func has_access_cells() -> bool:
	return not access_cells.is_empty()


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
	if max_distance_from_entry_cells < 0:
		return false
	if allowed_rotations.is_empty():
		return false
	for r in allowed_rotations:
		if not is_quarter_turn(int(r)):
			return false
	if not FACADE_SIDES.has(facade_side):
		return false
	for zid in required_zone_ids:
		if zid.strip_edges() == "":
			return false
	if not _access_config_valid():
		return false
	return true


func _access_config_valid() -> bool:
	if access_cells.is_empty():
		return true
	var base_rect := Rect2i(0, 0, width_cells, length_cells)
	var seen: Dictionary = {}
	for local in access_cells:
		if base_rect.has_point(local):
			return false
		if not _on_facade_side(local):
			return false
		if seen.has(local):
			return false
		seen[local] = true
	return true


func _on_facade_side(local: Vector2i) -> bool:
	match facade_side:
		"north":
			return local.y < 0
		"south":
			return local.y >= length_cells
		"east":
			return local.x >= width_cells
		"west":
			return local.x < 0
	return false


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


func facade_text() -> String:
	match facade_side:
		"north":
			return "nord"
		"east":
			return "est"
		"west":
			return "ouest"
	return "sud"


func access_text() -> String:
	if access_cells.is_empty():
		return "sans cellule d'accès"
	return "%d cellule(s) d'accès, façade %s" % [access_cells.size(), facade_text()]


func constraints_text() -> String:
	## Résumé lisible des contraintes de zone configurées dans la ressource.
	var parts: Array[String] = []
	if not required_zone_ids.is_empty():
		parts.append("zone " + ", ".join(required_zone_ids))
	if max_distance_from_entry_cells > 0:
		parts.append("à %d case(s) max de l'entrée" % max_distance_from_entry_cells)
	return " · ".join(parts)


func placement_rules_text() -> String:
	## Texte complet utilisé par le diagnostic interne (accès + contraintes éventuelles).
	var parts: Array[String] = []
	if not access_cells.is_empty():
		parts.append(access_text())
	var constraints := constraints_text()
	if constraints != "":
		parts.append(constraints)
	return " · ".join(parts)


func rotations_text() -> String:
	var parts: Array[String] = []
	for r in allowed_rotations:
		parts.append("%d°" % normalized_rotation(int(r)))
	return ", ".join(parts)
