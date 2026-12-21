class_name GridManager
extends RefCounted
## Source de vérité de la grille de placement : conversions monde <-> cellule,
## état des cellules (libre / occupée / réservée), occupants, zones et obstacles.
## Logique pure, sans affichage : testable sans lancer la scène de jeu.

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
const ROOM_WIDTH_CELLS := 14
const ROOM_DEPTH_CELLS := 8

var cell_size: float = 1.0
var origin: Vector2 = Vector2.ZERO
var cols: int = 0
var rows: int = 0
var cells: Dictionary = {}
var _zones: Dictionary = {}
var _objects: Dictionary = {}
var _obstacles: Dictionary = {}


# ───────────────────────────── Configuration ─────────────────────────────

func configure(p_origin: Vector2, p_cols: int, p_rows: int, p_cell_size: float = 1.0) -> void:
	origin = p_origin
	cols = maxi(0, p_cols)
	rows = maxi(0, p_rows)
	cell_size = maxf(0.1, p_cell_size)
	cells.clear()
	_zones.clear()
	_objects.clear()
	_obstacles.clear()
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


func configure_from_content(content: Dictionary, unlocked_rooms: Dictionary) -> void:
	## Construit la grille sur l'emprise du complexe (8 pièces intérieures + 3 parcelles).
	## Les pièces verrouillées sont réservées ; les autres sont constructibles.
	var rooms: Array = content.get("rooms", [])
	if rooms.is_empty():
		configure(Vector2.ZERO, 0, 0, 1.0)
		return
	var min_x := INF
	var min_z := INF
	var max_x := -INF
	var max_z := -INF
	for room in rooms:
		var pos: Vector2 = room.pos
		min_x = minf(min_x, pos.x - float(ROOM_WIDTH_CELLS) * 0.5)
		max_x = maxf(max_x, pos.x + float(ROOM_WIDTH_CELLS) * 0.5)
		min_z = minf(min_z, pos.y - float(ROOM_DEPTH_CELLS) * 0.5)
		max_z = maxf(max_z, pos.y + float(ROOM_DEPTH_CELLS) * 0.5)
	var p_origin := Vector2(min_x, min_z)
	var n_cols := int(round((max_x - min_x) / cell_size))
	var n_rows := int(round((max_z - min_z) / cell_size))
	configure(p_origin, n_cols, n_rows, cell_size)
	for room in rooms:
		var room_id := str(room.id)
		var pos: Vector2 = room.pos
		var start := Vector2i(
			int(round((pos.x - float(ROOM_WIDTH_CELLS) * 0.5 - origin.x) / cell_size)),
			int(round((pos.y - float(ROOM_DEPTH_CELLS) * 0.5 - origin.y) / cell_size))
		)
		var rect := Rect2i(start, Vector2i(ROOM_WIDTH_CELLS, ROOM_DEPTH_CELLS))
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
	if uid == "" or _objects.has(uid) or rect.size.x <= 0 or rect.size.y <= 0:
		return false
	if not is_area_free(rect):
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
	return true


func release(uid: String) -> bool:
	## Libère toutes les cases d'un occupant placé et retire son enregistrement.
	if not _objects.has(uid):
		return false
	var record: Dictionary = _objects[uid]
	var rect: Rect2i = record.cells
	for coord in iter_coords(rect):
		var cell := get_cell(coord)
		if cell != null and cell.state == STATE_OCCUPIED and cell.occupant_id == uid:
			_free_cell(cell)
	_objects.erase(uid)
	return true


func move_occupant(uid: String, new_rect: Rect2i, meta: Dictionary = {}) -> bool:
	## Déplacement atomique : vérifie la nouvelle zone (en ignorant l'ancienne) avant de libérer.
	if not _objects.has(uid):
		return false
	for coord in iter_coords(new_rect):
		var cell := get_cell(coord)
		if cell == null:
			return false
		if cell.state == STATE_FREE:
			continue
		if cell.state == STATE_OCCUPIED and cell.occupant_id == uid:
			continue
		return false
	var record: Dictionary = _objects[uid]
	var old_rect: Rect2i = record.cells
	for coord in iter_coords(old_rect):
		var cell := get_cell(coord)
		if cell != null and cell.state == STATE_OCCUPIED and cell.occupant_id == uid:
			_free_cell(cell)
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
	## Détecte automatiquement les murs et obstacles depuis la scène :
	## - StaticBody3D sur la couche 8 avec des BoxShape3D (murs, décor fixe, emplacements réservés) ;
	## - nœuds du groupe "grid_obstacles" (AABB de leurs maillages).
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
				var source := str(body.get_path()) if body.is_inside_tree() else str(body.name)
				var oid := "wall_%d_%s" % [index, str(body.name)]
				add_obstacle(oid, rect, source)
				index += 1
				count += 1
		if node.is_in_group(GRID_OBSTACLE_GROUP):
			# Un seul obstacle par objet : on ignore les sous-nœuds d'un nœud déjà marqué.
			if _has_group_ancestor(node, scene_root):
				continue
			var bounds := _node_world_aabb(node)
			# Filtre des volumes du décor : tapis plats, cadres muraux et coques géantes ignorés.
			if bounds.size.x < 0.11 or bounds.size.z < 0.11:
				continue
			if bounds.size.x > 7.0 or bounds.size.z > 7.0:
				continue
			if bounds.size.y < 0.15 or bounds.position.y > 0.85:
				continue
			var rect2 := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
			var source2 := str(node.get_path()) if node.is_inside_tree() else str(node.name)
			add_obstacle("group_%d_%s" % [index, str(node.name)], rect2, source2)
			index += 1
			count += 1
	return count


func _has_group_ancestor(node: Node, stop_at: Node) -> bool:
	var cur := node.get_parent()
	while cur != null and cur != stop_at:
		if cur.is_in_group(GRID_OBSTACLE_GROUP):
			return true
		cur = cur.get_parent()
	return false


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


func _node_world_aabb(node: Node) -> AABB:
	var found := false
	var out := AABB()
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi := node as MeshInstance3D
		out = mi.global_transform * mi.mesh.get_aabb()
		found = true
	else:
		for desc in node.find_children("*", "MeshInstance3D", true, false):
			var mi2 := desc as MeshInstance3D
			if mi2.mesh == null:
				continue
			var box: AABB = mi2.global_transform * mi2.mesh.get_aabb()
			if not found:
				out = box
				found = true
			else:
				out = out.merge(box)
	return out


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
