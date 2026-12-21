class_name GridManager
extends RefCounted
## Source de vérité de la GRILLE LOGIQUE de placement : conversions monde <-> cellule,
## état des cellules (libre / occupée / réservée), occupants, zones et obstacles.
## Logique pure, sans affichage : testable sans lancer la scène de jeu.
## La grille est indépendante du carrelage décoratif du sol : elle ne lit jamais ses
## nœuds, maillages, tuiles ou textures. Sa configuration propre (`cell_size` et
## `grid_origin`) vient de la ressource GridConfig data/grid/grid_config.tres.

const STATE_FREE := "free"
const STATE_OCCUPIED := "occupied"
const STATE_RESERVED := "reserved"
const KIND_PLACED := "placed"
const KIND_OBSTACLE := "obstacle"
const KIND_LOCKED := "locked"
const KIND_FORBIDDEN := "forbidden"
const ALL_ROTATIONS: Array[int] = [0, 90, 180, 270]
## Couche de collision des obstacles réservés à la grille (invisible, sans interaction).
const OBSTACLE_LAYER := 8
const GRID_OBSTACLE_GROUP := "grid_obstacles"
## Trame du complexe (comme le plan du monde) : modules de 14 × 8 m.
## Ce sont des dimensions en mètres ; le nombre de cases par pièce suit cell_size.
const ROOM_WIDTH_M := 14.0
const ROOM_DEPTH_M := 8.0
const DEFAULT_CONFIG_PATH := "res://data/grid/grid_config.tres"

var config: GridConfig
## Avertissements non bloquants de la dernière configuration (origine qui tronque
## une pièce, cellule qui ne divise pas 14 × 8 m, pièce mal alignée...).
var config_warnings: Array[String] = []

var cell_size: float = 1.0
var origin: Vector2 = Vector2.ZERO
var cols: int = 0
var rows: int = 0
var cells: Dictionary = {}
var _zones: Dictionary = {}
var _objects: Dictionary = {}
var _obstacles: Dictionary = {}
## Cellules d'accès réclamées par les objets placés (case -> uid). Ces cellules
## restent à l'état libre : elles sont seulement réservées à l'usage de l'objet.
var _access_claims: Dictionary = {}
## Points d'ancrage fixes de connectivité (entrée de zone, comptoir, établis actifs).
## Chaque entrée : {id, label, kind: "entry"|"service", zone_id, cells, footprint}.
var _service_anchors: Array[Dictionary] = []


# ───────────────────────────── Configuration ─────────────────────────────

func apply_config(p_config: GridConfig) -> void:
	## Applique la configuration propre à la grille (ressource ou valeurs par défaut).
	## Aucune lecture du décor ou du sol n'est effectuée ici.
	if p_config == null:
		return
	config = p_config
	cell_size = p_config.sanitized_cell_size()
	origin = p_config.sanitized_origin()


func configure(p_origin: Vector2, p_cols: int, p_rows: int, p_cell_size: float = 1.0) -> void:
	origin = p_origin
	cols = maxi(0, p_cols)
	rows = maxi(0, p_rows)
	cell_size = maxf(0.1, p_cell_size)
	cells.clear()
	_zones.clear()
	_objects.clear()
	_obstacles.clear()
	_access_claims.clear()
	_service_anchors.clear()
	for z in rows:
		for x in cols:
			var coord := Vector2i(x, z)
			var cell := GridCell.new()
			cell.coord = coord
			cell.size = cell_size
			cell.world_center = Vector3(
				origin.x + (float(x) + 0.5) * cell_size,
				0.0,
				origin.y + (float(z) + 0.5) * cell_size
			)
			cell.allowed_rotations = ALL_ROTATIONS.duplicate()
			cells[coord] = cell


func configure_from_content(content: Dictionary, unlocked_rooms: Dictionary, p_config: GridConfig = null) -> void:
	## Construit la grille sur l'emprise du complexe (8 pièces intérieures + 3 parcelles).
	## `cell_size` et `grid_origin` viennent de la ressource GridConfig fournie (ou de
	## celle déjà appliquée / de la ressource par défaut) ; l'emprise en cases est
	## déduite des dimensions des pièces et de cette origine, jamais du sol.
	## Les pièces verrouillées sont réservées ; les autres sont constructibles.
	var cfg := p_config if p_config != null else config
	if cfg == null and ResourceLoader.exists(DEFAULT_CONFIG_PATH):
		cfg = load(DEFAULT_CONFIG_PATH) as GridConfig
	config_warnings.clear()
	if cfg != null:
		apply_config(cfg)
	var rooms: Array = content.get("rooms", [])
	if rooms.is_empty():
		configure(origin, 0, 0, cell_size)
		return
	var min_x := INF
	var min_z := INF
	var max_x := -INF
	var max_z := -INF
	for room in rooms:
		var pos: Vector2 = room.pos
		min_x = minf(min_x, pos.x - ROOM_WIDTH_M * 0.5)
		max_x = maxf(max_x, pos.x + ROOM_WIDTH_M * 0.5)
		min_z = minf(min_z, pos.y - ROOM_DEPTH_M * 0.5)
		max_z = maxf(max_z, pos.y + ROOM_DEPTH_M * 0.5)
	var n_cols := maxi(0, int(ceil((max_x - origin.x) / cell_size - 0.00001)))
	var n_rows := maxi(0, int(ceil((max_z - origin.y) / cell_size - 0.00001)))
	var room_w_cells := maxi(1, int(round(ROOM_WIDTH_M / cell_size)))
	var room_d_cells := maxi(1, int(round(ROOM_DEPTH_M / cell_size)))
	if absf(float(room_w_cells) * cell_size - ROOM_WIDTH_M) > 0.001:
		config_warnings.append("cell_size %.3f m ne divise pas exactement les 14 m d'une pièce." % cell_size)
	if absf(float(room_d_cells) * cell_size - ROOM_DEPTH_M) > 0.001:
		config_warnings.append("cell_size %.3f m ne divise pas exactement les 8 m d'une pièce." % cell_size)
	if origin.x > min_x + 0.0001 or origin.y > min_z + 0.0001:
		config_warnings.append("grid_origin (%.3f, %.3f) ne couvre pas le bord des pièces (min %.3f, %.3f) : une partie de la grille est tronquée." % [origin.x, origin.y, min_x, min_z])
	for room in rooms:
		var rp: Vector2 = room.pos
		var gx := (rp.x - ROOM_WIDTH_M * 0.5 - origin.x) / cell_size
		var gz := (rp.y - ROOM_DEPTH_M * 0.5 - origin.y) / cell_size
		if absf(gx - round(gx)) > 0.001 or absf(gz - round(gz)) > 0.001:
			config_warnings.append("La pièce %s n'est pas alignée sur des cases entières depuis grid_origin." % str(room.id))
	var keep_origin := origin
	var keep_cell_size := cell_size
	configure(keep_origin, n_cols, n_rows, keep_cell_size)
	for room in rooms:
		var room_id := str(room.id)
		var pos: Vector2 = room.pos
		var start := Vector2i(
			int(round((pos.x - ROOM_WIDTH_M * 0.5 - origin.x) / cell_size)),
			int(round((pos.y - ROOM_DEPTH_M * 0.5 - origin.y) / cell_size))
		)
		var rect := Rect2i(start, Vector2i(room_w_cells, room_d_cells))
		if start.x < 0 or start.y < 0 or rect.end.x > cols or rect.end.y > rows:
			config_warnings.append("La pièce %s sort de l'emprise de la grille logique." % room_id)
		var zone_type := "exterior" if bool(room.get("exterior", false)) else "interior"
		var floor_y := 0.0 if room_id == "main_workshop" else 0.11
		add_zone(room_id, rect, zone_type, unlocked_rooms.has(room_id), ALL_ROTATIONS, floor_y)


func add_zone(zone_id: String, rect: Rect2i, zone_type: String, unlocked: bool, allowed_rotations: Array = ALL_ROTATIONS, floor_y: float = 0.0) -> void:
	_zones[zone_id] = {
		"id": zone_id, "rect": rect, "zone_type": zone_type, "unlocked": unlocked,
		"allowed_rotations": allowed_rotations.duplicate(), "floor_y": floor_y,
	}
	for z in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var cell := get_cell(Vector2i(x, z))
			if cell == null:
				continue
			cell.zone_id = zone_id
			cell.zone_type = zone_type
			cell.floor_y = floor_y
			cell.allowed_rotations = _int_array(allowed_rotations)
			cell.rules = {"zone_id": zone_id, "zone_type": zone_type, "unlocked": unlocked}
			if not unlocked and cell.state == STATE_FREE:
				cell.state = STATE_RESERVED
				cell.occupant_id = "locked:" + zone_id
				cell.occupant_kind = KIND_LOCKED


func set_zone_unlocked(zone_id: String, unlocked: bool) -> void:
	if not _zones.has(zone_id):
		return
	var zone: Dictionary = _zones[zone_id]
	zone["unlocked"] = unlocked
	var rect: Rect2i = zone.rect
	for z in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var cell := get_cell(Vector2i(x, z))
			if cell == null:
				continue
			cell.rules["unlocked"] = unlocked
			if unlocked:
				if cell.state == STATE_RESERVED and cell.occupant_kind == KIND_LOCKED:
					_free_cell(cell)
			elif cell.state == STATE_FREE:
				cell.state = STATE_RESERVED
				cell.occupant_id = "locked:" + zone_id
				cell.occupant_kind = KIND_LOCKED


func set_cell_allowed_rotations(coord: Vector2i, rotations: Array) -> void:
	var cell := get_cell(coord)
	if cell != null:
		cell.allowed_rotations = _int_array(rotations)


func set_cell_forbidden(coord: Vector2i, forbidden: bool) -> void:
	var cell := get_cell(coord)
	if cell == null:
		return
	cell.forbidden = forbidden
	if forbidden and cell.state == STATE_FREE:
		cell.state = STATE_RESERVED
		cell.occupant_id = "forbidden:%d,%d" % [coord.x, coord.y]
		cell.occupant_kind = KIND_FORBIDDEN
	elif not forbidden and cell.state == STATE_RESERVED and cell.occupant_kind == KIND_FORBIDDEN:
		_free_cell(cell)


func _int_array(values: Array) -> Array[int]:
	var out: Array[int] = []
	for v in values:
		out.append(int(v))
	return out


func get_zone_ids() -> Array[String]:
	var out: Array[String] = []
	for key in _zones.keys():
		out.append(str(key))
	out.sort()
	return out


func is_zone_unlocked(zone_id: String) -> bool:
	if not _zones.has(zone_id):
		return false
	return bool((_zones[zone_id] as Dictionary).get("unlocked", false))


func zones_share_edge(zone_a: String, zone_b: String) -> bool:
	## Deux zones sont adjacentes si leurs rectangles partagent un côté de longueur
	## non nulle (un simple contact par un coin ne suffit pas).
	if zone_a == zone_b or not _zones.has(zone_a) or not _zones.has(zone_b):
		return false
	var a: Rect2i = (_zones[zone_a] as Dictionary).get("rect", Rect2i())
	var b: Rect2i = (_zones[zone_b] as Dictionary).get("rect", Rect2i())
	if a.position.x == b.end.x or a.end.x == b.position.x:
		return maxi(a.position.y, b.position.y) < mini(a.end.y, b.end.y)
	if a.position.y == b.end.y or a.end.y == b.position.y:
		return maxi(a.position.x, b.position.x) < mini(a.end.x, b.end.x)
	return false


func zone_connected_component(zone_id: String) -> Array[String]:
	## Zones débloquées reliées par adjacence de bord : une zone verrouillée
	## interrompt le réseau sans modifier les objets déjà placés.
	var out: Array[String] = []
	if not is_zone_unlocked(zone_id):
		return out
	var seen: Dictionary = {zone_id: true}
	var queue: Array[String] = [zone_id]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		out.append(cur)
		for other in get_zone_ids():
			if seen.has(other) or not is_zone_unlocked(other):
				continue
			if not zones_share_edge(cur, other):
				continue
			seen[other] = true
			queue.append(other)
	return out


func are_zones_connected(zone_a: String, zone_b: String) -> bool:
	if zone_a == zone_b:
		return is_zone_unlocked(zone_a)
	return zone_connected_component(zone_a).has(zone_b)


# ───────────────────────────── Conversions ─────────────────────────────

func world_to_cell(world_pos: Vector3) -> Vector2i:
	return Vector2i(
		int(floor((world_pos.x - origin.x) / cell_size)),
		int(floor((world_pos.z - origin.y) / cell_size))
	)


func world_to_cell_2d(point: Vector2) -> Vector2i:
	return Vector2i(
		int(floor((point.x - origin.x) / cell_size)),
		int(floor((point.y - origin.y) / cell_size))
	)


func cell_to_world_center(coord: Vector2i) -> Vector3:
	return Vector3(
		origin.x + (float(coord.x) + 0.5) * cell_size,
		0.0,
		origin.y + (float(coord.y) + 0.5) * cell_size
	)


func cell_to_world_corner(coord: Vector2i) -> Vector3:
	return Vector3(origin.x + float(coord.x) * cell_size, 0.0, origin.y + float(coord.y) * cell_size)


func rect_to_world_center(rect: Rect2i) -> Vector3:
	return Vector3(
		origin.x + (float(rect.position.x) + float(rect.size.x) * 0.5) * cell_size,
		0.0,
		origin.y + (float(rect.position.y) + float(rect.size.y) * 0.5) * cell_size
	)


func is_inside(coord: Vector2i) -> bool:
	return cells.has(coord)


func get_cell(coord: Vector2i) -> GridCell:
	return cells.get(coord, null)


func get_state(coord: Vector2i) -> String:
	var cell := get_cell(coord)
	return cell.state if cell != null else ""


func get_occupant(coord: Vector2i) -> String:
	var cell := get_cell(coord)
	return cell.occupant_id if cell != null else ""


func get_zone_id(coord: Vector2i) -> String:
	var cell := get_cell(coord)
	return cell.zone_id if cell != null else ""


func iter_coords(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for z in range(rect.position.y, rect.position.y + rect.size.y):
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			out.append(Vector2i(x, z))
	return out



# ───────────────────────────── Cellules d'accès (revendication) ─────────────────────────────

func get_access_claims() -> Dictionary:
	## Table case -> uid des cellules d'accès revendiquées par les objets placés.
	return _access_claims


func access_cell_owner(coord: Vector2i, ignore_uid: String = "") -> String:
	var owner := str(_access_claims.get(coord, ""))
	if owner == ignore_uid:
		return ""
	return owner


func get_access_cells(uid: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var rec := get_object(uid)
	if rec.is_empty():
		return out
	var raw = rec.get("access_cells", [])
	if raw is Array:
		for c in raw:
			if c is Vector2i:
				out.append(c as Vector2i)
	return out


func _meta_access_cells(meta: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var raw = meta.get("access_cells", [])
	if raw is Array:
		for c in raw:
			if c is Vector2i:
				out.append(c as Vector2i)
	return out


func _can_place_access(rect: Rect2i, access: Array[Vector2i], uid: String, allow_old_own_cells: bool) -> bool:
	## Vérifie atomiquement que l'empreinte ne recouvre aucune cellule d'accès d'un
	## autre objet et que les nouvelles cellules d'accès sont libres (ou, pour un
	## déplacement, libérées par l'ancienne empreinte du même objet).
	for coord in iter_coords(rect):
		var owner := access_cell_owner(coord, uid)
		if owner != "":
			return false
	for coord in access:
		if rect.has_point(coord):
			return false
		var cell := get_cell(coord)
		if cell == null:
			return false
		var owner2 := access_cell_owner(coord, uid)
		if owner2 != "":
			return false
		if cell.state == STATE_FREE:
			continue
		if allow_old_own_cells and cell.state == STATE_OCCUPIED and cell.occupant_id == uid:
			continue
		return false
	return true


func _set_access_claims(uid: String, access: Array[Vector2i]) -> void:
	for coord in access:
		_access_claims[coord] = uid


func _release_access_claims(uid: String) -> void:
	for coord in _access_claims.keys():
		if str(_access_claims[coord]) == uid:
			_access_claims.erase(coord)


# ───────────────────────────── Ancrages de connectivité ─────────────────────────────

func clear_service_anchors() -> void:
	_service_anchors.clear()


func add_entry_anchor(anchor_id: String, label: String, zone_id: String, coord: Vector2i) -> bool:
	## Entrée de zone : la case doit exister et appartenir à la zone.
	var cell := get_cell(coord)
	if cell == null or cell.zone_id != zone_id:
		return false
	_remove_service_anchor(anchor_id)
	_service_anchors.append({
		"id": anchor_id, "label": label, "kind": "entry", "zone_id": zone_id,
		"cells": [coord], "footprint": Rect2i(),
	})
	return true


func add_entry_anchor_from_world(anchor_id: String, label: String, zone_id: String, world_point: Vector2) -> bool:
	## Entrée décrite par un point monde (porte, bord de pièce) : on retient la case
	## libre la plus proche dans la zone, sans écrire de coordonnée de case en dur.
	var coord := nearest_walkable_cell_in_zone(world_to_cell_2d(world_point), zone_id)
	if coord.x < 0 or coord.y < 0:
		return false
	return add_entry_anchor(anchor_id, label, zone_id, coord)


func add_footprint_anchor_rect(anchor_id: String, label: String, zone_id: String, footprint: Rect2i) -> bool:
	## Point d'ancrage fixe (comptoir, établi) : ses cases de contact sont les cases
	## libres adjacentes à cette empreinte solide, calculées à la validation.
	if footprint.size.x <= 0 or footprint.size.y <= 0:
		return false
	_remove_service_anchor(anchor_id)
	_service_anchors.append({
		"id": anchor_id, "label": label, "kind": "service", "zone_id": zone_id,
		"cells": [], "footprint": footprint,
	})
	return true


func _remove_service_anchor(anchor_id: String) -> void:
	for i in range(_service_anchors.size() - 1, -1, -1):
		if str((_service_anchors[i] as Dictionary).get("id", "")) == anchor_id:
			_service_anchors.remove_at(i)


func get_service_anchors() -> Array[Dictionary]:
	return _service_anchors


func get_zone_entry_anchor(zone_id: String) -> Dictionary:
	for entry in _service_anchors:
		if str(entry.get("kind", "")) == "entry" and str(entry.get("zone_id", "")) == zone_id:
			return entry
	return {}


func get_zone_entry_cell(zone_id: String) -> Vector2i:
	var entry := get_zone_entry_anchor(zone_id)
	if entry.is_empty():
		return Vector2i(-1, -1)
	var cells: Array = entry.get("cells", [])
	if cells.is_empty():
		return Vector2i(-1, -1)
	return cells[0] as Vector2i


func nearest_walkable_cell_in_zone(from_coord: Vector2i, zone_id: String) -> Vector2i:
	## Case libre la plus proche (distance de Manhattan, puis euclidienne, puis ordre
	## des coordonnées pour un résultat déterministe) appartenant à la zone.
	var best := Vector2i(-1, -1)
	var best_manhattan := 1 << 30
	var best_dist2 := 1 << 60
	for coord_key in cells.keys():
		var coord: Vector2i = coord_key
		var cell: GridCell = cells[coord_key]
		if cell.zone_id != zone_id or cell.state != STATE_FREE or cell.forbidden:
			continue
		var dx := absi(coord.x - from_coord.x)
		var dz := absi(coord.y - from_coord.y)
		var manhattan := dx + dz
		var dist2 := dx * dx + dz * dz
		if manhattan < best_manhattan or (manhattan == best_manhattan and dist2 < best_dist2) or (manhattan == best_manhattan and dist2 == best_dist2 and (best.x < 0 or coord.y < best.y or (coord.y == best.y and coord.x < best.x))):
			best = coord
			best_manhattan = manhattan
			best_dist2 = dist2
	return best


# ───────────────────────────── Occupation / bâtiments placés ─────────────────────────────

func is_area_free(rect: Rect2i, ignore_uid: String = "") -> bool:
	for coord in iter_coords(rect):
		var cell := get_cell(coord)
		if cell == null:
			return false
		if cell.state == STATE_FREE:
			continue
		if ignore_uid != "" and cell.state == STATE_OCCUPIED and cell.occupant_id == ignore_uid:
			continue
		return false
	return true


func occupy(rect: Rect2i, uid: String, kind: String = KIND_PLACED, building_id: String = "", meta: Dictionary = {}) -> bool:
	## Occupation atomique : si une seule case n'est pas libre, rien n'est modifié.
	## Pour un objet placé, les cellules d'accès éventuelles (meta.access_cells)
	## restent libres et sont revendiquées ; elles ne peuvent appartenir à personne d'autre.
	if uid == "" or _objects.has(uid) or rect.size.x <= 0 or rect.size.y <= 0:
		return false
	if not is_area_free(rect):
		return false
	var access: Array[Vector2i] = _meta_access_cells(meta) if kind == KIND_PLACED else []
	if kind == KIND_PLACED and not _can_place_access(rect, access, uid, false):
		return false
	for coord in iter_coords(rect):
		var cell: GridCell = cells[coord]
		cell.state = STATE_OCCUPIED if kind == KIND_PLACED else STATE_RESERVED
		cell.occupant_id = uid
		cell.occupant_kind = kind
	var record: Dictionary = {
		"uid": uid, "building_id": building_id, "cells": rect,
		"anchor": rect.position, "footprint": rect.size, "rotation": 0,
	}
	for key in meta.keys():
		record[key] = meta[key]
	_objects[uid] = record
	if kind == KIND_PLACED and not access.is_empty():
		_set_access_claims(uid, access)
	return true


func release(uid: String) -> bool:
	## Libère toutes les cases d'un occupant placé, ses cellules d'accès et son enregistrement.
	if not _objects.has(uid):
		return false
	var record: Dictionary = _objects[uid]
	var rect: Rect2i = record.cells
	for coord in iter_coords(rect):
		var cell := get_cell(coord)
		if cell != null and cell.state == STATE_OCCUPIED and cell.occupant_id == uid:
			_free_cell(cell)
	_release_access_claims(uid)
	_objects.erase(uid)
	return true


func move_occupant(uid: String, new_rect: Rect2i, meta: Dictionary = {}) -> bool:
	## Déplacement atomique : vérifie la nouvelle zone et les cellules d'accès (en
	## ignorant l'ancienne empreinte et les anciennes revendications du même objet)
	## avant de libérer quoi que ce soit.
	if not _objects.has(uid):
		return false
	for coord in iter_coords(new_rect):
		var cell := get_cell(coord)
		if cell == null:
			return false
		if access_cell_owner(coord, uid) != "":
			return false
		if cell.state == STATE_FREE:
			continue
		if cell.state == STATE_OCCUPIED and cell.occupant_id == uid:
			continue
		return false
	var access: Array[Vector2i] = _meta_access_cells(meta)
	if not _can_place_access(new_rect, access, uid, true):
		return false
	var record: Dictionary = _objects[uid]
	var old_rect: Rect2i = record.cells
	for coord in iter_coords(old_rect):
		var cell := get_cell(coord)
		if cell != null and cell.state == STATE_OCCUPIED and cell.occupant_id == uid:
			_free_cell(cell)
	_release_access_claims(uid)
	for coord in iter_coords(new_rect):
		var cell: GridCell = cells[coord]
		cell.state = STATE_OCCUPIED
		cell.occupant_id = uid
		cell.occupant_kind = KIND_PLACED
	record["cells"] = new_rect
	record["anchor"] = new_rect.position
	record["footprint"] = new_rect.size
	for key in meta.keys():
		record[key] = meta[key]
	_objects[uid] = record
	if not access.is_empty():
		_set_access_claims(uid, access)
	return true


func restore_object(uid: String, building_id: String, anchor: Vector2i, rotation: int, footprint: Vector2i, meta: Dictionary = {}) -> bool:
	var rect := Rect2i(anchor, footprint)
	var merged: Dictionary = {"anchor": anchor, "rotation": rotation, "footprint": footprint}
	for key in meta.keys():
		merged[key] = meta[key]
	return occupy(rect, uid, KIND_PLACED, building_id, merged)


func has_object(uid: String) -> bool:
	return _objects.has(uid)


func get_object(uid: String) -> Dictionary:
	return _objects.get(uid, {})


func get_objects() -> Dictionary:
	return _objects


func get_object_at(coord: Vector2i) -> String:
	var cell := get_cell(coord)
	if cell != null and cell.state == STATE_OCCUPIED and cell.occupant_kind == KIND_PLACED:
		return cell.occupant_id
	return ""


func _free_cell(cell: GridCell) -> void:
	cell.state = STATE_FREE
	cell.occupant_id = ""
	cell.occupant_kind = ""


func clear_objects() -> void:
	for uid in _objects.keys():
		release(str(uid))


# ───────────────────────────── Obstacles (murs, décor fixe) ─────────────────────────────

func add_obstacle(obstacle_id: String, world_rect: Rect2, source: String = "scene") -> int:
	## Réserve les cases touchées par une emprise monde (AABB au sol).
	if world_rect.size.x <= 0.0 or world_rect.size.y <= 0.0:
		return 0
	var min_x := int(floor((world_rect.position.x - origin.x) / cell_size))
	var min_z := int(floor((world_rect.position.y - origin.y) / cell_size))
	var max_x := int(floor((world_rect.end.x - origin.x - 0.00001) / cell_size))
	var max_z := int(floor((world_rect.end.y - origin.y - 0.00001) / cell_size))
	var rect := Rect2i(Vector2i(min_x, min_z), Vector2i(max_x - min_x + 1, max_z - min_z + 1))
	return _add_obstacle_rect(obstacle_id, rect, world_rect, source)


func add_obstacle_cells(obstacle_id: String, rect: Rect2i, source: String = "manual") -> int:
	var world_rect := Rect2(
		origin + Vector2(rect.position) * cell_size,
		Vector2(rect.size) * cell_size
	)
	return _add_obstacle_rect(obstacle_id, rect, world_rect, source)


func _add_obstacle_rect(obstacle_id: String, rect: Rect2i, world_rect: Rect2, source: String) -> int:
	if _obstacles.has(obstacle_id):
		_remove_obstacle_cells(obstacle_id)
	_obstacles[obstacle_id] = {"id": obstacle_id, "cells": rect, "world_rect": world_rect, "source": source}
	var marked := 0
	for coord in iter_coords(rect):
		var cell := get_cell(coord)
		if cell == null:
			continue
		if cell.state == STATE_FREE:
			cell.state = STATE_RESERVED
			cell.occupant_id = "obstacle:" + obstacle_id
			cell.occupant_kind = KIND_OBSTACLE
			marked += 1
		elif cell.state == STATE_RESERVED and cell.occupant_kind == KIND_OBSTACLE:
			# Deux obstacles peuvent se toucher : on garde le premier occupant.
			marked += 1
	return marked


func _remove_obstacle_cells(obstacle_id: String) -> void:
	if not _obstacles.has(obstacle_id):
		return
	var rect: Rect2i = _obstacles[obstacle_id].cells
	for coord in iter_coords(rect):
		var cell := get_cell(coord)
		if cell != null and cell.state == STATE_RESERVED and cell.occupant_id == "obstacle:" + obstacle_id:
			_free_cell(cell)
	_obstacles.erase(obstacle_id)


func clear_obstacles() -> void:
	for id in _obstacles.keys():
		_remove_obstacle_cells(str(id))
	_obstacles.clear()


func get_obstacles() -> Dictionary:
	return _obstacles


func obstacle_at_rect(rect: Rect2i) -> Dictionary:
	## Retourne le premier obstacle qui intersecte l'emprise (marge comprise).
	for id in _obstacles.keys():
		var obs: Dictionary = _obstacles[id]
		var obs_rect: Rect2i = obs.cells
		if obs_rect.intersects(rect):
			return obs
	return {}


func obstacle_at_coord(coord: Vector2i) -> Dictionary:
	var cell := get_cell(coord)
	if cell != null and cell.state == STATE_RESERVED and cell.occupant_kind == KIND_OBSTACLE:
		var oid := str(cell.occupant_id).trim_prefix("obstacle:")
		if _obstacles.has(oid):
			return _obstacles[oid]
	return {}


func rebuild_obstacles_from_scene(scene_root: Node, clear: bool = true) -> int:
	## Détecte automatiquement les murs et obstacles depuis la scène uniquement par
	## leurs volumes physiques : StaticBody3D sur la couche 8 avec des BoxShape3D
	## (murs, comptoir, établis réservés et volumes de collision créés par ShopWorld
	## pour le décor fixe). Aucun maillage, aucune tuile et aucun carrelage n'est lu.
	## Aucune liste de cases n'est écrite en dur : la grille lit les volumes présents.
	if clear:
		clear_obstacles()
	if scene_root == null:
		return 0
	var count := 0
	var nodes: Array[Node] = []
	_collect_descendants(scene_root, nodes)
	var index := 0
	for node in nodes:
		if node.is_queued_for_deletion() or _has_queued_ancestor(node, scene_root):
			continue
		if node is StaticBody3D and (int((node as StaticBody3D).collision_layer) & OBSTACLE_LAYER) != 0:
			var body := node as StaticBody3D
			for ch in body.get_children():
				if not (ch is CollisionShape3D):
					continue
				var cs := ch as CollisionShape3D
				if cs.disabled or not (cs.shape is BoxShape3D):
					continue
				var box := cs.shape as BoxShape3D
				var gt := cs.global_transform
				var sc := gt.basis.get_scale()
				var sx := absf(box.size.x * sc.x)
				var sz := absf(box.size.z * sc.z)
				if sx <= 0.0001 or sz <= 0.0001:
					continue
				var rect := Rect2(gt.origin.x - sx * 0.5, gt.origin.z - sz * 0.5, sx, sz)
				var source := str(body.get_meta("grid_obstacle_source", str(body.get_path()) if body.is_inside_tree() else str(body.name)))
				var oid := str(body.get_meta("grid_obstacle_id", "wall_%d_%s" % [index, str(body.name)]))
				add_obstacle(oid, rect, source)
				index += 1
				count += 1
	return count


func _has_queued_ancestor(node: Node, stop_at: Node) -> bool:
	var cur := node.get_parent()
	while cur != null and cur != stop_at:
		if cur.is_queued_for_deletion():
			return true
		cur = cur.get_parent()
	return false


func _collect_descendants(node: Node, out: Array[Node]) -> void:
	for ch in node.get_children():
		out.append(ch)
		_collect_descendants(ch, out)



# ───────────────────────────── Diagnostic / instantané ─────────────────────────────

func snapshot() -> Dictionary:
	var obj_keys := _objects.keys()
	obj_keys.sort()
	var objects_out: Array = []
	for uid in obj_keys:
		var rec: Dictionary = _objects[uid]
		objects_out.append({
			"uid": str(rec.uid), "building_id": str(rec.building_id),
			"anchor": rec.anchor, "rotation": int(rec.rotation),
			"footprint": rec.footprint, "cells": rec.cells,
		})
	var cell_keys := cells.keys()
	cell_keys.sort_custom(func(a, b): return (a.y < b.y) or (a.y == b.y and a.x < b.x))
	var occupied_out: Array = []
	for coord in cell_keys:
		var cell: GridCell = cells[coord]
		if cell.state != STATE_FREE:
			occupied_out.append({
				"coord": coord, "state": cell.state,
				"occupant_id": cell.occupant_id, "occupant_kind": cell.occupant_kind,
				"zone_id": cell.zone_id,
			})
	var obs_keys := _obstacles.keys()
	obs_keys.sort()
	var obs_out: Array = []
	for oid in obs_keys:
		var obs: Dictionary = _obstacles[oid]
		obs_out.append({"id": str(oid), "cells": obs.cells, "source": str(obs.source)})
	return {
		"cell_size": cell_size, "origin": origin, "cols": cols, "rows": rows,
		"objects": objects_out, "non_free_cells": occupied_out, "obstacles": obs_out,
	}


func count_state(state: String) -> int:
	var n := 0
	for cell in cells.values():
		if (cell as GridCell).state == state:
			n += 1
	return n
