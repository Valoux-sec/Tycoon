extends "res://scripts/world_pathfinding.gd"
## Obstacles continus, glissement le long des obstacles et déplacement des personnages.

## Liste unique des acteurs pour la séparation de ce frame : évite de parcourir les
## deux racines et d'allouer un tableau à chaque pas de chaque acteur.
var _frame_actors: Array = []
var _frame_actors_valid: bool = false
## Obstacles des personnages (murs, mobilier, établis) recalculés quand l'état change.
var _actor_obstacles: Array = []
var _actor_obstacle_key: String = ""

func _actor_obstacle_signature() -> String:
	if game == null or game.c.is_empty():
		return ""
	var parts: Array = []
	for room in game.c.rooms:
		if bool(room.get("exterior", false)):
			continue
		var rid := str(room.id)
		if not _room_is_open(rid):
			continue
		parts.append(rid)
		var owned: Dictionary = game.room_items.get(rid, {})
		for item_id in owned.keys():
			if bool(owned[item_id]):
				parts.append(rid + ":" + str(item_id))
	for slot in game.c.get("bench_slots", []):
		var sid := str(slot.get("id", ""))
		if game.bench_levels.has(sid):
			parts.append("bench:" + sid)
	return "|".join(parts)

func _refresh_actor_obstacles(force: bool = false) -> void:
	## Reconstruit les obstacles des personnages et la grille de navigation quand les
	## pièces, modules ou établis changent.
	if game == null or game.c.is_empty():
		_actor_obstacles.clear()
		_actor_bounds.clear()
		_actor_obstacle_key = ""
		_nav_cells = PackedByteArray()
		_nav_cols = 0
		_nav_rows = 0
		_nav_ready = false
		_nav_generation += 1
		return
	var key := _actor_obstacle_signature()
	if not force and key == _actor_obstacle_key:
		return
	_actor_obstacle_key = key
	_actor_obstacles = _build_actor_obstacles()
	_actor_bounds.clear()
	for raw in _actor_obstacles:
		_actor_bounds.append((raw as Rect2).grow(ACTOR_RADIUS))
	_nav_rebuild()

func _build_actor_obstacles() -> Array:
	## Murs des 8 pièces intérieures (avec porte et passages logiques), comptoir,
	## mobilier fixe et acheté des annexes, et établis annexes débloqués.
	# L'allée centrale du salon est accessible depuis le parvis. Les assises
	# sont au bord des deux rangées, hors de la zone de collision des dossiers.
	var lounge := GameContent.LOUNGE_BOUNDS
	var out: Array = [
		ACTOR_COUNTER_RECT,
		Rect2(lounge.position, Vector2(lounge.size.x, 0.36)),
		Rect2(lounge.position.x, lounge.end.y - 0.36, lounge.size.x, 0.36),
		Rect2(lounge.end.x - 0.15, lounge.position.y, 0.15, lounge.size.y),
		Rect2(2.28, -6.73, 0.46, 0.46), Rect2(2.28, -9.37, 0.46, 0.46),
	]
	var gaps_by_room: Dictionary = {}
	for room in game.c.rooms:
		if bool(room.get("exterior", false)):
			continue
		gaps_by_room[str(room.id)] = {"south": [], "north": [], "west": [], "east": []}
	if gaps_by_room.has("reception"):
		(gaps_by_room["reception"]["south"] as Array).append([0.0, ACTOR_ENTRANCE_HALF_WIDTH])
	for raw_passage in ACTOR_PASSAGES:
		var passage: Dictionary = raw_passage
		if not _passage_open(passage):
			continue
		var a := str(passage.a)
		var b := str(passage.b)
		if not gaps_by_room.has(a) or not gaps_by_room.has(b):
			continue
		var pt: Vector2 = passage.point
		var d: Vector2 = passage.dir
		if absf(d.x) > 0.5:
			var side_a := "east" if d.x > 0.0 else "west"
			var side_b := "west" if d.x > 0.0 else "east"
			(gaps_by_room[a][side_a] as Array).append([pt.y, ACTOR_PASSAGE_HALF_WIDTH])
			(gaps_by_room[b][side_b] as Array).append([pt.y, ACTOR_PASSAGE_HALF_WIDTH])
		else:
			var side_a2 := "north" if d.y > 0.0 else "south"
			var side_b2 := "south" if d.y > 0.0 else "north"
			(gaps_by_room[a][side_a2] as Array).append([pt.x, ACTOR_PASSAGE_HALF_WIDTH])
			(gaps_by_room[b][side_b2] as Array).append([pt.x, ACTOR_PASSAGE_HALF_WIDTH])
	var hx := ACTOR_INTERIOR_HALF.x
	var hz := ACTOR_INTERIOR_HALF.y
	var th := ACTOR_WALL_THICKNESS
	for room in game.c.rooms:
		if bool(room.get("exterior", false)):
			continue
		var rid := str(room.id)
		var rp: Vector2 = room.pos
		var gaps: Dictionary = gaps_by_room.get(rid, {})
		var x0 := rp.x - hx - th
		var x1 := rp.x + hx + th
		var z0 := rp.y - hz - th
		var z1 := rp.y + hz + th
		# Un seul mur par boundary partagée : mur nord et est de chaque pièce, plus sud
		# et ouest sur le pourtour du complexe (pas de double mur qui empiète).
		var has_south := false
		var has_west := false
		for other in game.c.rooms:
			if bool(other.get("exterior", false)):
				continue
			var op: Vector2 = other.pos
			if absf(op.x - rp.x) < 0.5 and absf(op.y - (rp.y - GridManager.ROOM_DEPTH_M)) < 0.5:
				has_south = true
			if absf(op.y - rp.y) < 0.5 and absf(op.x - (rp.x - GridManager.ROOM_WIDTH_M)) < 0.5:
				has_west = true
		if not has_south:
			_add_actor_wall(out, Rect2(x0, z0, x1 - x0, th), true, gaps.get("south", []))
		_add_actor_wall(out, Rect2(x0, rp.y + hz, x1 - x0, th), true, gaps.get("north", []))
		if not has_west:
			_add_actor_wall(out, Rect2(x0, z0, th, z1 - z0), false, gaps.get("west", []))
		_add_actor_wall(out, Rect2(rp.x + hx, z0, th, z1 - z0), false, gaps.get("east", []))
		for raw_fixed in ACTOR_ROOM_FIXED_OBSTACLES.get(rid, []):
			var fixed: Array = raw_fixed
			var fx := float(fixed[2])
			var fz := float(fixed[3])
			out.append(Rect2(rp.x + float(fixed[0]) - fx, rp.y + float(fixed[1]) - fz, fx * 2.0, fz * 2.0))
		if not _room_is_open(rid):
			continue
		var owned: Dictionary = game.room_items.get(rid, {})
		for item in game.room_build_items(rid):
			if not owned.has(item.id):
				continue
			if rid == "main_workshop" and str(item.id) == "workbench":
				continue
			var half := _actor_item_half(item)
			if half.x <= 0.0 or half.y <= 0.0:
				continue
			var lp: Vector2 = item.local
			out.append(Rect2(rp.x + lp.x - half.x, rp.y + lp.y - half.y, half.x * 2.0, half.y * 2.0))
	for slot in game.c.get("bench_slots", []):
		var sid := str(slot.get("id", ""))
		if not game.bench_levels.has(sid):
			continue
		var bench_room := _slot_room_id(sid)
		if bench_room == "" or not _room_is_open(bench_room):
			continue
		var sp: Vector2 = _slot_world_pos(sid)
		out.append(Rect2(sp.x - ACTOR_BENCH_HALF.x, sp.y - ACTOR_BENCH_HALF.y, ACTOR_BENCH_HALF.x * 2.0, ACTOR_BENCH_HALF.y * 2.0))
	return out

func _add_actor_wall(out: Array, rect: Rect2, horizontal: bool, gaps: Array) -> void:
	## Découpe un mur autour des ouvertures (porte ou passage logique).
	if gaps.is_empty():
		out.append(rect)
		return
	var sorted: Array = gaps.duplicate()
	sorted.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	var start := rect.position.x if horizontal else rect.position.y
	var end := rect.end.x if horizontal else rect.end.y
	var cursor := start
	for raw_gap in sorted:
		var gap: Array = raw_gap
		var g0 := maxf(start, float(gap[0]) - float(gap[1]))
		var g1 := minf(end, float(gap[0]) + float(gap[1]))
		if g0 > cursor + 0.001:
			if horizontal:
				out.append(Rect2(cursor, rect.position.y, g0 - cursor, rect.size.y))
			else:
				out.append(Rect2(rect.position.x, cursor, rect.size.x, g0 - cursor))
		cursor = maxf(cursor, g1)
	if end > cursor + 0.001:
		if horizontal:
			out.append(Rect2(cursor, rect.position.y, end - cursor, rect.size.y))
		else:
			out.append(Rect2(rect.position.x, cursor, rect.size.x, end - cursor))

func _actor_item_half(item: Dictionary) -> Vector2:
	var item_id := str(item.get("id", ""))
	if ACTOR_ITEM_HALF_SIZES.has(item_id):
		return ACTOR_ITEM_HALF_SIZES[item_id] as Vector2
	var item_type := str(item.get("type", ""))
	return ACTOR_ITEM_HALF_DEFAULTS.get(item_type, Vector2.ZERO) as Vector2

func _actor_blocked(point: Vector3) -> bool:
	var p := Vector2(point.x, point.z)
	for raw in _actor_bounds:
		if (raw as Rect2).has_point(p):
			return true
	return false

func _blocking_obstacle(point: Vector3) -> Rect2:
	var p := Vector2(point.x, point.z)
	for i in _actor_bounds.size():
		if (_actor_bounds[i] as Rect2).has_point(p):
			return _actor_obstacles[i] as Rect2
	return Rect2()

func _blocked_exit_dir(point: Vector3) -> Vector3:
	## Direction la plus courte pour sortir des obstacles qui contiennent déjà le point.
	var p := Vector2(point.x, point.z)
	var best_dist := INF
	var best_dir := Vector3.ZERO
	for raw in _actor_bounds:
		var r := raw as Rect2
		if not r.has_point(p):
			continue
		var exits := [
			[p.x - r.position.x, Vector3(-1.0, 0.0, 0.0)],
			[r.end.x - p.x, Vector3(1.0, 0.0, 0.0)],
			[p.y - r.position.y, Vector3(0.0, 0.0, -1.0)],
			[r.end.y - p.y, Vector3(0.0, 0.0, 1.0)],
		]
		for raw_exit in exits:
			var dist := float(raw_exit[0])
			if dist < best_dist:
				best_dist = dist
				best_dir = raw_exit[1]
	return best_dir

func _resolve_actor_step(node: CharacterVisual, flat_pos: Vector3, dir: Vector3, step: float) -> Vector3:
	## Avance d'un pas ; si un obstacle (comptoir, mur, meuble) bloque, glisse le long de son bord
	## au lieu de le traverser. La direction de glissement est mémorisée tant que le pas
	## direct reste bloqué : sans cela le personnage oscille devant l'obstacle.
	var candidate := flat_pos + dir * step
	if _actor_blocked(flat_pos):
		# Déjà dans un obstacle (repli défensif) : sort par le bord le plus proche
		# au lieu de traverser le meuble en ligne droite.
		node.remove_meta("actor_slide")
		var exit_dir := _blocked_exit_dir(flat_pos)
		return flat_pos + exit_dir * step if exit_dir != Vector3.ZERO else flat_pos
	if not _actor_blocked(candidate):
		node.remove_meta("actor_slide")
		return candidate
	var blocker := _blocking_obstacle(candidate)
	var stored: Vector3 = node.get_meta("actor_slide", Vector3.ZERO)
	if stored != Vector3.ZERO and not _actor_blocked(flat_pos + stored * step):
		return flat_pos + stored * step
	var options := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var best := flat_pos
	var best_dir := Vector3.ZERO
	var best_score := -1e9
	for raw_opt in options:
		var opt: Vector3 = raw_opt
		var c := flat_pos + opt * step
		if _actor_blocked(c):
			continue
		var score := opt.dot(dir)
		if absf(score) < 0.05 and blocker.size.x > 0.0:
			var center := blocker.get_center()
			var away := Vector3(flat_pos.x - center.x, 0.0, flat_pos.z - center.y)
			if away.length_squared() < 0.0001:
				away = Vector3(0.01, 0.0, 0.0)
			away = away.normalized()
			score = 0.01 + opt.dot(away) * 0.001
		if score > best_score:
			best_score = score
			best = c
			best_dir = opt
	if best_dir != Vector3.ZERO:
		node.set_meta("actor_slide", best_dir)
	return best

func _collect_frame_actors() -> void:
	## Liste unique des acteurs pour la séparation de ce frame : évite de parcourir les
	## deux racines et d'allouer un tableau à chaque pas de chaque acteur.
	_frame_actors.clear()
	if characters_root != null:
		for ch in characters_root.get_children():
			if ch is CharacterVisual and is_instance_valid(ch):
				_frame_actors.append(ch)
	if customers_root != null:
		for ch in customers_root.get_children():
			if ch is CharacterVisual and is_instance_valid(ch):
				_frame_actors.append(ch)

func _separate_actor(node: CharacterVisual, next: Vector3, desired_dir: Vector3 = Vector3.ZERO) -> Vector3:
	## Garde une distance minimale entre personnages : pas de superposition ni de passage
	## au travers d'un voisin (file d'attente, croisements à l'accueil).
	# Les clients sortants ou encore dehors ne bloquent personne et ne sont pas poussés.
	if node.has_meta("leaving") or node.has_meta("entering"):
		return next
	# Anti-interblocage : un acteur immobilisé par une grappe d'autres acteurs
	# ignore brièvement la séparation pour se dégager (les murs restent bloquants).
	if bool(node.get_meta("actor_ghosted", false)):
		return next
	var push := Vector3.ZERO
	var tangent_push := Vector3.ZERO
	var dir_flat := Vector3(desired_dir.x, 0.0, desired_dir.z)
	if dir_flat.length_squared() > 0.0001:
		dir_flat = dir_flat.normalized()
	else:
		dir_flat = Vector3.ZERO
	var left_dir := Vector3(-dir_flat.z, 0.0, dir_flat.x) if dir_flat != Vector3.ZERO else Vector3.ZERO
	if not _frame_actors_valid:
		_collect_frame_actors()
	for raw_other in _frame_actors:
		var other: CharacterVisual = raw_other
		if other == node or not is_instance_valid(other):
			continue
		var op := other.global_position
		var dx := next.x - op.x
		var dz := next.z - op.z
		var d2 := dx * dx + dz * dz
		if d2 >= ACTOR_MIN_DIST * ACTOR_MIN_DIST:
			continue
		if other.has_meta("leaving") or other.has_meta("entering") or bool(other.get_meta("actor_ghosted", false)):
			continue
		var d := sqrt(d2)
		var away := Vector3(dx / d, 0.0, dz / d) if d > 0.001 else Vector3(1.0, 0.0, 0.0)
		var overlap := ACTOR_MIN_DIST - d
		push += away * overlap
		# Contournement : un voisin devant soi se passe par la gauche (les deux
		# personnages qui se croisent choisissent donc des côtés opposés).
		if dir_flat != Vector3.ZERO:
			var ahead := -away.dot(dir_flat)
			if ahead > 0.05:
				tangent_push += left_dir * overlap * ahead
	if push.length_squared() > 0.0000001 or tangent_push.length_squared() > 0.0000001:
		var avoidance := push + tangent_push * 1.15
		var cand := next + avoidance.limit_length(0.18)
		if not _actor_blocked(cand):
			return cand
		if tangent_push.length_squared() > 0.0000001 and dir_flat != Vector3.ZERO:
			var side_cand := next + tangent_push.limit_length(0.18)
			if not _actor_blocked(side_cand):
				return side_cand
	return next

func _move_character(node: CharacterVisual, target: Vector3, delta: float, speed: float) -> bool:
	if not is_instance_valid(node):
		return true
	var pos := node.global_position
	# Les acteurs déjà à destination n'ont besoin ni d'une recherche de chemin
	# ni d'écritures de métadonnées à chaque image.
	if pos.x == target.x and pos.z == target.z:
		if int(node.get_meta("rest_generation", -1)) == _nav_generation and node.get_meta("rest_pos", Vector3.INF) == pos:
			return true
		if not _nav_point_blocked(Vector2(target.x, target.z)):
			var rest := Vector3(pos.x, _floor_y_at(pos.x, pos.z), pos.z)
			node.global_position = rest
			node.set_meta("rest_pos", rest)
			node.set_meta("rest_generation", _nav_generation)
			return true
	var flat_pos := Vector3(pos.x, 0.0, pos.z)
	var flat_target := Vector3(target.x, 0.0, target.z)
	var target_changed := false
	if not node.has_meta("actor_route_target"):
		node.set_meta("actor_route_target", flat_target)
		target_changed = true
	elif (node.get_meta("actor_route_target") as Vector3).distance_squared_to(flat_target) > 0.0001:
		if node.has_meta("actor_slide"):
			node.remove_meta("actor_slide")
		node.set_meta("actor_route_target", flat_target)
		target_changed = true
	var flat_2d := Vector2(flat_pos.x, flat_pos.z)
	var need_path := target_changed or not node.has_meta("actor_nav_path") or int(node.get_meta("actor_nav_generation", -1)) != _nav_generation
	if not need_path and node.has_meta("actor_nav_last_pos"):
		var last_pos: Vector2 = node.get_meta("actor_nav_last_pos")
		if last_pos.distance_to(flat_2d) > maxf(0.75, speed * delta * 1.5 + 0.35):
			need_path = true
	var path := PackedVector2Array()
	if node.has_meta("actor_nav_path"):
		path = node.get_meta("actor_nav_path")
	if not need_path and path.is_empty() and bool(node.get_meta("actor_nav_start_blocked", false)) and not _nav_point_blocked(flat_2d):
		need_path = true
	if need_path:
		path = _nav_find_path(flat_pos, flat_target)
		node.set_meta("actor_nav_path", path)
		node.set_meta("actor_nav_index", 0)
		node.set_meta("actor_nav_generation", _nav_generation)
		# Une cible inaccessible n'est pas relancée à chaque image ; seul un départ
		# bloqué qui se libère (sortie d'obstacle) ou un changement d'état réessaie.
		node.set_meta("actor_nav_start_blocked", _nav_point_blocked(flat_2d))
	if path.is_empty():
		return _move_character_legacy(node, pos, flat_pos, flat_target, delta, speed)
	var path_idx := clampi(int(node.get_meta("actor_nav_index", 0)), 0, maxi(0, path.size() - 1))
	var cur := flat_pos
	var remaining := speed * delta
	var y_k := clampf(delta * 12.0, 0.0, 1.0)
	var last_dir := Vector3.ZERO
	var moved := false
	while remaining > 0.0001 and path_idx < path.size():
		var wp := path[path_idx]
		var to_wp := Vector3(wp.x - cur.x, 0.0, wp.y - cur.z)
		var d := to_wp.length()
		if d <= 0.07:
			path_idx += 1
			continue
		var dir := to_wp / d
		var allowed := minf(d, remaining)
		var step_moved := false
		# Sous-étapes bornées : à vitesse ×8 avec une image lente, un pas unique pourrait
		# sauter toute la bande bloquante d'un mur ou d'un meuble.
		while allowed > 0.0001:
			var chunk := minf(allowed, ACTOR_MAX_STEP)
			var before := cur
			var next := _resolve_actor_step(node, cur, dir, chunk)
			next = _separate_actor(node, next, dir)
			cur = Vector3(next.x, 0.0, next.z)
			allowed -= chunk
			remaining -= chunk
			if cur.distance_squared_to(before) > 0.0000001:
				step_moved = true
				moved = true
			else:
				remaining = 0.0
				break
		if not step_moved:
			break
		last_dir = dir
		if Vector2(cur.x, cur.z).distance_to(wp) <= 0.07:
			path_idx += 1
	node.set_meta("actor_nav_index", path_idx)
	if path_idx >= path.size():
		var final_p := path[path.size() - 1]
		if Vector2(cur.x, cur.z).distance_to(final_p) <= 0.07:
			# La hauteur suit le sol de la zone traversée.
			node.global_position = Vector3(final_p.x, lerpf(pos.y, _floor_y_at(final_p.x, final_p.y), y_k), final_p.y)
			node.set_meta("actor_nav_last_pos", final_p)
			node.set_meta("actor_ghosted", false)
			node.set_meta("actor_ghost_left", 0.0)
			node.set_meta("actor_stuck_time", 0.0)
			# Arrivée vraie uniquement si le dernier point est la cible exacte (pas la
			# cellule libre voisine d'une cible bloquée).
			var target_2d := Vector2(flat_target.x, flat_target.z)
			return not _nav_point_blocked(target_2d) and final_p.distance_to(target_2d) <= 0.01
	node.global_position = Vector3(cur.x, lerpf(pos.y, _floor_y_at(cur.x, cur.z), y_k), cur.z)
	node.set_meta("actor_nav_last_pos", Vector2(cur.x, cur.z))
	# Détecte l'immobilisme dû à la foule (pas aux obstacles) et dégage l'acteur.
	var progress_now := Vector2(cur.x, cur.z).distance_to(Vector2(flat_pos.x, flat_pos.z))
	if bool(node.get_meta("actor_ghosted", false)):
		var ghost_left := maxf(0.0, float(node.get_meta("actor_ghost_left", 0.0)) - delta)
		node.set_meta("actor_ghost_left", ghost_left)
		if ghost_left <= 0.0:
			node.set_meta("actor_ghosted", false)
	elif progress_now < maxf(0.01, speed * delta * 0.12):
		var stuck := float(node.get_meta("actor_stuck_time", 0.0)) + delta
		if stuck >= 1.2:
			node.set_meta("actor_ghosted", true)
			node.set_meta("actor_ghost_left", 0.65)
			node.set_meta("actor_stuck_time", 0.0)
		else:
			node.set_meta("actor_stuck_time", stuck)
	else:
		node.set_meta("actor_stuck_time", 0.0)
	if moved and last_dir != Vector3.ZERO:
		var desired_yaw := atan2(-last_dir.x, -last_dir.z)
		node.rotation.y = lerp_angle(node.rotation.y, desired_yaw, clampf(delta * 11.0, 0.0, 1.0))
	if not moved and path_idx < path.size():
		# Bloqué ou dévié hors du chemin : on replanifie au prochain appel si le prochain
		# point n'est plus visible.
		if not _nav_line_clear(Vector2(cur.x, cur.z), path[path_idx]):
			node.remove_meta("actor_nav_path")
	return false

func _move_character_legacy(node: CharacterVisual, pos: Vector3, flat_pos: Vector3, flat_target: Vector3, delta: float, speed: float) -> bool:
	## Repli quand aucun chemin de grille n'existe (départ dans un obstacle, salle fermée) :
	## visée directe et glissement, avec sortie par le bord le plus proche si nécessaire.
	var steer := _route_steer_point(flat_pos, flat_target)
	var at_final := steer.distance_squared_to(flat_target) < 0.0001
	var dist := flat_pos.distance_to(steer)
	var y_k := clampf(delta * 12.0, 0.0, 1.0)
	if dist > 0.07:
		var remaining := minf(dist, speed * delta)
		var dir := (steer - flat_pos) / dist
		var cur := flat_pos
		while remaining > 0.0001:
			var chunk := minf(remaining, ACTOR_MAX_STEP)
			var next := _resolve_actor_step(node, cur, dir, chunk)
			next = _separate_actor(node, next, dir)
			cur = Vector3(next.x, 0.0, next.z)
			remaining -= chunk
		node.global_position = Vector3(cur.x, lerpf(pos.y, _floor_y_at(cur.x, cur.z), y_k), cur.z)
		node.set_meta("actor_nav_last_pos", Vector2(cur.x, cur.z))
		if cur.distance_squared_to(flat_pos) > 0.0000001:
			var desired_yaw := atan2(-dir.x, -dir.z)
			node.rotation.y = lerp_angle(node.rotation.y, desired_yaw, clampf(delta * 11.0, 0.0, 1.0))
		return at_final and cur.distance_to(flat_target) <= 0.07
	if not at_final:
		node.global_position = Vector3(steer.x, lerpf(pos.y, _floor_y_at(steer.x, steer.z), y_k), steer.z)
		node.set_meta("actor_nav_last_pos", Vector2(steer.x, steer.z))
		return false
	node.global_position = Vector3(flat_target.x, lerpf(pos.y, _floor_y_at(flat_target.x, flat_target.z), y_k), flat_target.z)
	node.set_meta("actor_nav_last_pos", Vector2(flat_target.x, flat_target.z))
	return true

func _customer_walk(node: CharacterVisual, target: Vector3, delta: float, speed: float) -> bool:
	var p := node.global_position
	var outside := p.z < GameContent.DOOR_WALL_Z
	var target_outside := target.z < GameContent.DOOR_WALL_Z
	if outside != target_outside:
		# Franchissement du mur d'entrée : rejoindre le couloir de la porte (x≈0), puis traverser
		# vers le point opposé. Sans ce point de passage, un client visant un siège latéral
		# rebroussait chemin indéfiniment devant la porte.
		if absf(p.x) > GameContent.DOOR_CORRIDOR_HALF_WIDTH:
			var near_door: Vector3 = GameContent.DOOR_OUTSIDE if outside else GameContent.DOOR_INSIDE
			if not _move_character(node, near_door, delta, speed):
				return false
		var far_door: Vector3 = GameContent.DOOR_INSIDE if outside else GameContent.DOOR_OUTSIDE
		if not _move_character(node, far_door, delta, speed):
			return false
	return _move_character(node, target, delta, speed)
