extends "res://scripts/world_atmosphere.gd"
## Grille de navigation, itinéraires A* et emplacements d'établi.

## Mêmes obstacles élargis du rayon des personnages (tests continus et grille de navigation).
var _actor_bounds: Array = []
var _nav_cells: PackedByteArray = PackedByteArray()
var _nav_cols: int = 0
var _nav_rows: int = 0
var _nav_ready: bool = false
var _nav_generation: int = 0

func _slot_room_id(sid: String) -> String:
	## Pièce active d'un emplacement d'établi (contrat noyau, avec repli sûr).
	if game == null:
		return ""
	if game.has_method("slot_room_id"):
		return str(game.call("slot_room_id", sid))
	var slot: Dictionary = game.slot_def(sid)
	var gate := str(slot.get("gating_room", ""))
	if gate == "main_workshop" and not game.unlocked_rooms.has("main_workshop"):
		return "reception"
	return gate

func _slot_world_pos(sid: String) -> Vector2:
	## Position monde de l'établi : hybride dans l'Accueil tant que l'Atelier n'est pas construit.
	if game == null:
		return Vector2.ZERO
	if game.has_method("slot_world_pos"):
		var v = game.call("slot_world_pos", sid)
		if v is Vector2:
			return v
	var slot: Dictionary = game.slot_def(sid)
	var gate := str(slot.get("gating_room", ""))
	if gate == "main_workshop":
		var active := _slot_room_id(sid)
		var room: Dictionary = game.room_def(active)
		var rp: Vector2 = room.get("pos", Vector2.ZERO)
		var local_v: Vector2 = slot.get("hybrid_local" if active == "reception" else "local", slot.get("pos", Vector2.ZERO))
		return rp + local_v
	var p = slot.get("pos", Vector2.ZERO)
	return p if p is Vector2 else Vector2.ZERO

func _slot_floor_y(sid: String) -> float:
	if game != null and game.has_method("slot_floor_y"):
		return float(game.call("slot_floor_y", sid))
	return 0.0 if _slot_room_id(sid) == "reception" else 0.11

func _floor_y_at(x: float, z: float) -> float:
	## Hauteur du sol sous (x, z) : Accueil de base à 0, pièces annexes surélevées à 0,11.
	if z < GameContent.DOOR_WALL_Z:
		return GameContent.LOUNGE_FLOOR if GameContent.LOUNGE_BOUNDS.has_point(Vector2(x, z)) else 0.05
	if absf(x) <= 7.05 and absf(z) <= 4.05:
		return 0.0
	if _floor_room_bounds.is_empty() and game != null and not game.c.is_empty():
		_refresh_floor_room_bounds()
	for raw in _floor_room_bounds:
		var b: Vector4 = raw
		if x >= b.x and x <= b.z and z >= b.y and z <= b.w:
			return 0.11
	return 0.0

func _room_is_open(room_id: String) -> bool:
	return room_id == "reception" or (game != null and game.unlocked_rooms.has(room_id))

func _passage_open(passage: Dictionary) -> bool:
	return _room_is_open(str(passage.a)) and _room_is_open(str(passage.b))

func _room_id_at(x: float, z: float) -> String:
	if game == null:
		return ""
	var edge_match := ""
	for room in game.c.rooms:
		if bool(room.get("exterior", false)):
			continue
		var rp: Vector2 = room.pos
		var dx := absf(x - rp.x)
		var dz := absf(z - rp.y)
		if dx < ACTOR_ROOM_HALF.x and dz < ACTOR_ROOM_HALF.y:
			return str(room.id)
		if dx <= ACTOR_ROOM_HALF.x and dz <= ACTOR_ROOM_HALF.y and edge_match == "":
			edge_match = str(room.id)
	return edge_match

func _room_path(from_room: String, to_room: String) -> Array:
	## Chemin le plus court entre deux pièces par les passages logiques ouverts.
	if from_room == to_room:
		return [from_room]
	var queue: Array = [from_room]
	var came: Dictionary = {from_room: ""}
	var head := 0
	while head < queue.size():
		var cur := str(queue[head])
		head += 1
		for raw in ACTOR_PASSAGES:
			var passage: Dictionary = raw
			if not _passage_open(passage):
				continue
			var a := str(passage.a)
			var b := str(passage.b)
			var nxt := b if a == cur else (a if b == cur else "")
			if nxt == "" or came.has(nxt):
				continue
			came[nxt] = cur
			if nxt == to_room:
				var path: Array = [to_room]
				var node := to_room
				while str(came[node]) != "":
					node = str(came[node])
					path.push_front(node)
				return path
			queue.append(nxt)
	return []

func _route_steer_point(flat_pos: Vector3, flat_target: Vector3) -> Vector3:
	## Point de visée immédiat : la cible finale dans la même pièce, sinon le passage
	## logique vers la pièce suivante (décalé de 0,45 m dans la pièce d'arrivée).
	var from_room := _room_id_at(flat_pos.x, flat_pos.z)
	var to_room := _room_id_at(flat_target.x, flat_target.z)
	if from_room == "" or to_room == "" or from_room == to_room:
		return flat_target
	var path := _room_path(from_room, to_room)
	if path.size() < 2:
		return flat_target
	var next_room := str(path[1])
	for raw in ACTOR_PASSAGES:
		var passage: Dictionary = raw
		if not _passage_open(passage):
			continue
		var a := str(passage.a)
		var b := str(passage.b)
		var pt: Vector2 = passage.point
		var d: Vector2 = passage.dir
		if a == from_room and b == next_room:
			return Vector3(pt.x + d.x * ACTOR_WAYPOINT_OFFSET, 0.0, pt.y + d.y * ACTOR_WAYPOINT_OFFSET)
		if b == from_room and a == next_room:
			return Vector3(pt.x - d.x * ACTOR_WAYPOINT_OFFSET, 0.0, pt.y - d.y * ACTOR_WAYPOINT_OFFSET)
	return flat_target

func _nav_rebuild() -> void:
	## Rasterise les obstacles (élargis du rayon des personnages) dans une grille de
	## navigation : une cellule est libre si son centre n'est dans aucun obstacle.
	_nav_generation += 1
	_nav_cols = 0
	_nav_rows = 0
	_nav_cells = PackedByteArray()
	if _actor_bounds.is_empty():
		_nav_ready = false
		return
	var cell := ACTOR_NAV_CELL
	_nav_cols = int(ceil(ACTOR_NAV_BOUNDS.size.x / cell))
	_nav_rows = int(ceil(ACTOR_NAV_BOUNDS.size.y / cell))
	_nav_cells.resize(_nav_cols * _nav_rows)
	_nav_cells.fill(0)
	var origin := ACTOR_NAV_BOUNDS.position
	for raw in _actor_bounds:
		var r := raw as Rect2
		var ix0 := clampi(int(ceil((r.position.x - origin.x) / cell - 0.5)), 0, _nav_cols)
		var ix1 := clampi(int(ceil((r.end.x - origin.x) / cell - 0.5)), 0, _nav_cols)
		var iz0 := clampi(int(ceil((r.position.y - origin.y) / cell - 0.5)), 0, _nav_rows)
		var iz1 := clampi(int(ceil((r.end.y - origin.y) / cell - 0.5)), 0, _nav_rows)
		for iz in range(iz0, iz1):
			var row := iz * _nav_cols
			for ix in range(ix0, ix1):
				_nav_cells[row + ix] = 1
	_nav_ready = _nav_cols > 0 and _nav_rows > 0

func _nav_cell_of(p: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int(floor((p.x - ACTOR_NAV_BOUNDS.position.x) / ACTOR_NAV_CELL)), 0, maxi(0, _nav_cols - 1)),
		clampi(int(floor((p.y - ACTOR_NAV_BOUNDS.position.y) / ACTOR_NAV_CELL)), 0, maxi(0, _nav_rows - 1)))

func _nav_cell_center(c: Vector2i) -> Vector2:
	return Vector2(
		ACTOR_NAV_BOUNDS.position.x + (float(c.x) + 0.5) * ACTOR_NAV_CELL,
		ACTOR_NAV_BOUNDS.position.y + (float(c.y) + 0.5) * ACTOR_NAV_CELL)

func _nav_cell_blocked(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= _nav_cols or c.y >= _nav_rows:
		return true
	return _nav_cells[c.y * _nav_cols + c.x] != 0

func _nav_point_blocked(p: Vector2) -> bool:
	for raw in _actor_bounds:
		if (raw as Rect2).has_point(p):
			return true
	return false

func _nav_line_clear(a: Vector2, b: Vector2) -> bool:
	## Ligne de vue échantillonnée contre les obstacles continus (élargis du rayon).
	var delta := b - a
	var samples := maxi(1, int(ceil(delta.length() / (ACTOR_NAV_CELL * 0.5))))
	for i in range(samples + 1):
		var t := float(i) / float(samples)
		if _nav_point_blocked(a + delta * t):
			return false
	return true

func _nav_goal_cell(goal_p: Vector2, goal_free: bool, max_ring: int = 16) -> Vector2i:
	## Cellule libre la plus proche de la cible ; si la cible est libre, exige en plus une
	## ligne de vue dégagée depuis le centre de la cellule pour finir le trajet au point exact.
	var base := _nav_cell_of(goal_p)
	var fallback := Vector2i(-1, -1)
	var fallback_d := INF
	for ring in range(0, max_ring + 1):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dz in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var c := Vector2i(base.x + dx, base.y + dz)
				if _nav_cell_blocked(c):
					continue
				var center := _nav_cell_center(c)
				var dd := center.distance_squared_to(goal_p)
				if dd < fallback_d:
					fallback_d = dd
					fallback = c
				if goal_free and not _nav_line_clear(center, goal_p):
					continue
				if dd < best_d:
					best_d = dd
					best = c
		if best.x >= 0:
			return best
		if not goal_free and fallback.x >= 0 and ring > 0:
			return fallback
	return fallback

func _nav_heuristic(a: Vector2i, b: Vector2i) -> float:
	var dx := absf(float(a.x - b.x))
	var dy := absf(float(a.y - b.y))
	return maxf(dx, dy) + 0.41421356 * minf(dx, dy)

func _nav_find_cell_path(start: Vector2i, goal: Vector2i) -> PackedInt32Array:
	## A* 8 directions sur la grille libre, sans couper les coins des obstacles.
	var out := PackedInt32Array()
	if _nav_cols <= 0 or _nav_rows <= 0 or _nav_cell_blocked(start) or _nav_cell_blocked(goal):
		return out
	var total := _nav_cols * _nav_rows
	var start_id := start.y * _nav_cols + start.x
	var goal_id := goal.y * _nav_cols + goal.x
	if start_id == goal_id:
		out.append(start_id)
		return out
	var g_score := PackedFloat32Array()
	g_score.resize(total)
	g_score.fill(INF)
	var came := PackedInt32Array()
	came.resize(total)
	came.fill(-1)
	var closed := PackedByteArray()
	closed.resize(total)
	closed.fill(0)
	var heap_ids: Array = []
	var heap_keys := PackedFloat32Array()
	g_score[start_id] = 0.0
	came[start_id] = -2
	heap_ids.append(start_id)
	heap_keys.append(_nav_heuristic(start, goal))
	var found := false
	while not heap_ids.is_empty():
		var top_id: int = heap_ids[0]
		var last_i := heap_ids.size() - 1
		var last_id: int = heap_ids[last_i]
		var last_key: float = heap_keys[last_i]
		heap_ids.pop_back()
		heap_keys.resize(last_i)
		if not heap_ids.is_empty():
			heap_ids[0] = last_id
			heap_keys[0] = last_key
			var down := 0
			var heap_n := heap_ids.size()
			while true:
				var li := down * 2 + 1
				if li >= heap_n:
					break
				var ri := li + 1
				var si := li
				if ri < heap_n and heap_keys[ri] < heap_keys[li]:
					si = ri
				if heap_keys[down] <= heap_keys[si]:
					break
				var ti: int = heap_ids[down]
				heap_ids[down] = heap_ids[si]
				heap_ids[si] = ti
				var tk := heap_keys[down]
				heap_keys[down] = heap_keys[si]
				heap_keys[si] = tk
				down = si
		var cur := top_id
		if closed[cur] != 0:
			continue
		closed[cur] = 1
		if cur == goal_id:
			found = true
			break
		var cx := cur % _nav_cols
		var cz := floori(float(cur) / float(_nav_cols))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nx := cx + dx
				var nz := cz + dz
				if _nav_cell_blocked(Vector2i(nx, nz)):
					continue
				if dx != 0 and dz != 0:
					if _nav_cell_blocked(Vector2i(cx + dx, cz)) or _nav_cell_blocked(Vector2i(cx, cz + dz)):
						continue
				var nid := nz * _nav_cols + nx
				if closed[nid] != 0:
					continue
				var step_cost := 1.41421356 if (dx != 0 and dz != 0) else 1.0
				var ng := g_score[cur] + step_cost
				if ng >= g_score[nid] - 0.00001:
					continue
				g_score[nid] = ng
				came[nid] = cur
				var nf := ng + _nav_heuristic(Vector2i(nx, nz), goal)
				heap_ids.append(nid)
				heap_keys.append(nf)
				var up := heap_ids.size() - 1
				while up > 0:
					var hp := (up - 1) >> 1
					if heap_keys[hp] <= heap_keys[up]:
						break
					var hi_id: int = heap_ids[hp]
					heap_ids[hp] = heap_ids[up]
					heap_ids[up] = hi_id
					var hi_key := heap_keys[hp]
					heap_keys[hp] = heap_keys[up]
					heap_keys[up] = hi_key
					up = hp
	if not found:
		return out
	var cur_id := goal_id
	while cur_id >= 0:
		out.append(cur_id)
		cur_id = came[cur_id]
	out.reverse()
	return out

func _nav_find_path(from: Vector3, to: Vector3) -> PackedVector2Array:
	## Itinéraire lissé (points de virage) vers la cible ; vide si elle est inaccessible
	## ou si le départ est déjà dans un obstacle.
	var out := PackedVector2Array()
	if not _nav_ready:
		return out
	var from_p := Vector2(from.x, from.z)
	var goal_p := Vector2(to.x, to.z)
	if _nav_point_blocked(from_p):
		return out
	var start_cell := _nav_cell_of(from_p)
	if _nav_cell_blocked(start_cell):
		return out
	var goal_free := not _nav_point_blocked(goal_p)
	var goal_cell := _nav_goal_cell(goal_p, goal_free)
	if goal_cell.x < 0:
		return out
	var cells := _nav_find_cell_path(start_cell, goal_cell)
	if cells.is_empty():
		return out
	var centers := PackedVector2Array()
	centers.append(_nav_cell_center(start_cell))
	var prev_dir := Vector2i.ZERO
	for i in range(1, cells.size()):
		var a := cells[i - 1]
		var b := cells[i]
		var ac := Vector2i(a % _nav_cols, floori(float(a) / float(_nav_cols)))
		var bc := Vector2i(b % _nav_cols, floori(float(b) / float(_nav_cols)))
		var dir := bc - ac
		if i > 1 and dir != prev_dir:
			centers.append(_nav_cell_center(ac))
		prev_dir = dir
	if cells.size() > 1:
		var lc := cells[cells.size() - 1]
		centers.append(_nav_cell_center(Vector2i(lc % _nav_cols, floori(float(lc) / float(_nav_cols)))))
	if goal_free and _nav_line_clear(centers[centers.size() - 1], goal_p):
		if centers[centers.size() - 1].distance_to(goal_p) > 0.001:
			centers.append(goal_p)
	# Lissage glouton par ligne de vue depuis la position réelle de départ.
	var anchor := from_p
	var idx := 0
	while idx < centers.size():
		var far := idx
		for j in range(idx + 1, centers.size()):
			if _nav_line_clear(anchor, centers[j]):
				far = j
		out.append(centers[far])
		anchor = centers[far]
		idx = far + 1
	return out
