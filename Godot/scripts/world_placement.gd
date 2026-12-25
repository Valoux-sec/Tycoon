extends "res://scripts/world_actors.gd"
## Placement par grille : grille logique, obstacles de collision, overlay de debug et saisie.

func _init_grid_placement() -> void:
	if game == null:
		return
	if grid_config == null:
		grid_config = GRID_CONFIG if GRID_CONFIG != null else GridConfig.new()
	grid_manager = GridManager.new()
	grid_manager.apply_config(grid_config)
	grid_obstacle_root = Node3D.new()
	grid_obstacle_root.name = "GridObstacles"
	add_child(grid_obstacle_root)
	grid_debug_overlay = GridDebugOverlay.new()
	grid_debug_overlay.name = "GridDebugOverlay"
	add_child(grid_debug_overlay)
	grid_debug_overlay.set_shown(game.grid_debug_visible)
	placement_manager = PlacementManager.new()
	placement_manager.name = "PlacementManager"
	add_child(placement_manager)
	placement_manager.setup(game, grid_manager, Callable(self, "_create_placeable_visual"))
	placement_manager.placed.connect(_on_grid_object_changed)
	placement_manager.moved.connect(_on_grid_object_changed)
	placement_manager.removed.connect(_on_grid_object_changed)
	_refresh_grid_world()

func _refresh_grid_world() -> void:
	## Reconstruit la grille logique depuis le contenu et sa GridConfig, ajoute les
	## obstacles lus par collisions (§ couche 8 / groupe grid_obstacles), restaure les
	## objets placés puis reconstruit l'overlay de debug s'il est visible. Aucune lecture
	## du carrelage.
	if grid_manager == null or placement_manager == null or game == null or game.c.is_empty():
		return
	grid_manager.configure_from_content(game.c, game.unlocked_rooms, grid_config)
	for warning_text in grid_manager.config_warnings:
		push_warning("[Grille] " + warning_text)
	_build_grid_obstacle_proxies()
	grid_manager.rebuild_obstacles_from_scene(self, false)
	_configure_connectivity_anchors()
	placement_manager.restore_from_game()
	_refresh_grid_debug_overlay()

func _configure_connectivity_anchors() -> void:
	## Points d'ancrage de connectivité, dérivés du contenu et des volumes physiques :
	## - entrée de chaque zone débloquée (case de la porte réelle pour la pièce qui
	##   contient GameContent.DOOR_INSIDE, bord sud sinon) ;
	## - comptoir fixe et établis actifs d'une pièce débloquée, à partir de leurs volumes
	##   de collision et de la zone lue sur la grille (jamais de nom de pièce ni de
	##   coordonnée de case écrits en dur).
	## Les cellules d'accès des objets placés (étagères, banc, caisse, kiosque) sont
	## ajoutées dynamiquement par le validateur depuis BuildingData.
	if grid_manager == null or game == null or game.c.is_empty():
		return
	grid_manager.clear_service_anchors()
	var door_cell := grid_manager.world_to_cell(Vector3(GameContent.DOOR_INSIDE.x, 0.0, GameContent.DOOR_INSIDE.z))
	var door_zone := grid_manager.get_zone_id(door_cell)
	for room in game.c.rooms:
		var rid := str(room.get("id", ""))
		if rid == "" or not game.unlocked_rooms.has(rid):
			continue
		var rp: Vector2 = room.get("pos", Vector2.ZERO)
		var entry_point := Vector2(rp.x, rp.y - GridManager.ROOM_DEPTH_M * 0.5 + 0.5)
		if rid == door_zone:
			entry_point = Vector2(GameContent.DOOR_INSIDE.x, GameContent.DOOR_INSIDE.z)
		grid_manager.add_entry_anchor_from_world("entry_" + rid, "Entrée — " + str(room.get("name", rid)), rid, entry_point)
	var counter_obs: Dictionary = grid_manager.get_obstacles().get("GridLegacyMainCounter", {})
	if not counter_obs.is_empty():
		var counter_cells: Rect2i = counter_obs.get("cells", Rect2i())
		var counter_zone := grid_manager.get_zone_id(counter_cells.position)
		if counter_zone != "" and game.unlocked_rooms.has(counter_zone):
			grid_manager.add_footprint_anchor_rect("counter", "Comptoir d'accueil", counter_zone, counter_cells)
	for slot in game.c.get("bench_slots", []):
		var sid := str(slot.get("id", ""))
		if sid == "" or not game.bench_levels.has(sid):
			continue
		var bench_obs: Dictionary = grid_manager.get_obstacles().get("GridLegacyBench_%s" % sid, {})
		if bench_obs.is_empty():
			continue
		var bench_cells: Rect2i = bench_obs.get("cells", Rect2i())
		# Zone réelle de l'empreinte : un établi hybride appartient à l'Accueil tant que
		# l'Atelier n'est pas construit, puis à l'Atelier une fois débloqué.
		var bench_center := bench_cells.position + Vector2i(bench_cells.size.x / 2, bench_cells.size.y / 2)
		var bench_zone := grid_manager.get_zone_id(bench_center)
		if bench_zone == "":
			bench_zone = grid_manager.get_zone_id(bench_cells.position)
		if bench_zone == "" or not game.unlocked_rooms.has(bench_zone):
			continue
		grid_manager.add_footprint_anchor_rect("workbench_" + sid, str(slot.get("label", "Établi " + sid)), bench_zone, bench_cells)

func _refresh_grid_debug_overlay() -> void:
	## Reconstruction paresseuse : le maillage n'est construit que si l'overlay est visible.
	if grid_debug_overlay == null or grid_manager == null or not grid_debug_overlay.visible:
		return
	grid_debug_overlay.rebuild(grid_manager)

func _on_grid_object_changed(_record: Dictionary = {}) -> void:
	_refresh_grid_debug_overlay()

func set_grid_debug_visible(enabled: bool) -> void:
	## Affiche l'overlay puis le reconstruit ; le masquer ne relance aucune reconstruction.
	if grid_debug_overlay == null:
		return
	grid_debug_overlay.set_shown(enabled)
	if enabled:
		_refresh_grid_debug_overlay()

func toggle_grid_debug() -> bool:
	## Bascule l'overlay de debug interne de la grille logique (touche F9).
	if game != null:
		return game.request_grid_debug_toggle()
	set_grid_debug_visible(not (grid_debug_overlay != null and grid_debug_overlay.visible))
	return grid_debug_overlay != null and grid_debug_overlay.visible

func _on_grid_debug_toggled(enabled: bool) -> void:
	set_grid_debug_visible(enabled)

func _build_grid_obstacle_proxies() -> void:
	## Volumes de collision (couche 8, sans interaction) lus automatiquement par GridManager :
	## - murs périphériques de chaque pièce ou parcelle (1 case d'épaisseur, côté intérieur) ;
	## - 12 emplacements d'établis legacy réservés (les établis futurs ne doivent jamais
	##   entrer en conflit avec un objet plaçable) ;
	## - comptoir fixe de l'atelier principal (inclus dans la coque Sculta monolithique).
	if grid_obstacle_root == null:
		return
	for ch in grid_obstacle_root.get_children():
		grid_obstacle_root.remove_child(ch)
		ch.queue_free()
	for room in game.c.rooms:
		var rid := str(room.id)
		var rp: Vector2 = room.pos
		var x0 := rp.x - 7.0
		var x1 := rp.x + 7.0
		var z0 := rp.y - 4.0
		var z1 := rp.y + 4.0
		# Façade sud logique : si la porte réelle se trouve sur ce bord (z0 aligné sur
		# DOOR_WALL_Z), le mur est ouvert autour de la porte pour que la case d'entrée
		# communique avec la pièce sans être bloquée par le comptoir.
		var door_on_z0 := absf(z0 - GameContent.DOOR_WALL_Z) < 0.01 and GameContent.DOOR_INSIDE.x > x0 and GameContent.DOOR_INSIDE.x < x1
		if door_on_z0:
			var gap_start := clampf(GameContent.DOOR_INSIDE.x - GRID_ENTRANCE_OPENING_HALF_M, x0, x1)
			var gap_end := clampf(GameContent.DOOR_INSIDE.x + GRID_ENTRANCE_OPENING_HALF_M, x0, x1)
			if gap_start - x0 > 0.01:
				var lw := gap_start - x0
				_add_grid_obstacle_box("GridWall_%s_SL" % rid, Vector3(x0 + lw * 0.5, 0.8, z0 + 0.5), Vector3(lw, 1.6, 1.0))
			if x1 - gap_end > 0.01:
				var rw := x1 - gap_end
				_add_grid_obstacle_box("GridWall_%s_SR" % rid, Vector3(gap_end + rw * 0.5, 0.8, z0 + 0.5), Vector3(rw, 1.6, 1.0))
		else:
			_add_grid_obstacle_box("GridWall_%s_N" % rid, Vector3(rp.x, 0.8, z0 + 0.5), Vector3(14.0, 1.6, 1.0))
		_add_grid_obstacle_box("GridWall_%s_S" % rid, Vector3(rp.x, 0.8, z1 - 0.5), Vector3(14.0, 1.6, 1.0))
		_add_grid_obstacle_box("GridWall_%s_W" % rid, Vector3(x0 + 0.5, 0.8, rp.y), Vector3(1.0, 1.6, 6.0))
		_add_grid_obstacle_box("GridWall_%s_E" % rid, Vector3(x1 - 0.5, 0.8, rp.y), Vector3(1.0, 1.6, 6.0))
	for slot in game.c.bench_slots:
		var sid := str(slot.id)
		var sp: Vector2 = _slot_world_pos(sid)
		var bench_floor := _slot_floor_y(sid)
		_add_grid_obstacle_box("GridLegacyBench_%s" % sid, Vector3(sp.x, bench_floor + 0.45, sp.y), Vector3(2.0, 0.9, 1.1))
	_add_grid_obstacle_box("GridLegacyMainCounter", Vector3(0.0, 0.45, -2.5), Vector3(4.0, 0.9, 1.0))
	# Décor fixe tagué grid_obstacles : converti ici en volumes de collision couche 8.
	# GridManager ne lit ensuite QUE ces collisions, jamais les maillages ni le sol.
	var decor_nodes: Array[Node] = []
	_collect_grid_group_candidates(self, decor_nodes)
	var decor_index := 0
	for node in decor_nodes:
		if node.is_queued_for_deletion() or _has_grid_group_ancestor(node, self):
			continue
		if not (node is Node3D):
			continue
		var bounds := _grid_group_world_aabb(node)
		# Même filtre que l'ancienne lecture : tapis plats, cadres muraux et coques géantes ignorés.
		if bounds.size.x < 0.11 or bounds.size.z < 0.11:
			continue
		if bounds.size.x > 7.0 or bounds.size.z > 7.0:
			continue
		if bounds.size.y < 0.15 or bounds.position.y > 0.85:
			continue
		var rect := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
		var oid := "group_%d_%s" % [decor_index, str(node.name)]
		var body := _add_grid_obstacle_box(
			"GridDecor_%d_%s" % [decor_index, str(node.name)],
			Vector3(rect.position.x + rect.size.x * 0.5, 0.8, rect.position.y + rect.size.y * 0.5),
			Vector3(rect.size.x, 1.6, rect.size.y)
		)
		body.set_meta("grid_obstacle_id", oid)
		body.set_meta("grid_obstacle_source", str(node.get_path()) if node.is_inside_tree() else str(node.name))
		decor_index += 1

func _collect_grid_group_candidates(node: Node, out: Array[Node]) -> void:
	for ch in node.get_children():
		if ch.is_in_group(GridManager.GRID_OBSTACLE_GROUP):
			out.append(ch)
		_collect_grid_group_candidates(ch, out)

func _has_grid_group_ancestor(node: Node, stop_at: Node) -> bool:
	var cur := node.get_parent()
	while cur != null and cur != stop_at:
		if cur.is_in_group(GridManager.GRID_OBSTACLE_GROUP):
			return true
		cur = cur.get_parent()
	return false

func _grid_group_world_aabb(node: Node) -> AABB:
	## AABB monde des maillages d'un nœud tagué, utilisé uniquement pour fabriquer sa
	## boîte de collision couche 8 ; GridManager ne voit ensuite que cette collision.
	var found := false
	var out := AABB()
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi := node as MeshInstance3D
		if mi.is_inside_tree():
			out = mi.global_transform * mi.mesh.get_aabb()
			found = true
	else:
		for desc in node.find_children("*", "MeshInstance3D", true, false):
			var mi2 := desc as MeshInstance3D
			if mi2.mesh == null or not mi2.is_inside_tree():
				continue
			var box: AABB = mi2.global_transform * mi2.mesh.get_aabb()
			if not found:
				out = box
				found = true
			else:
				out = out.merge(box)
	if not found:
		return AABB()
	return out

func _add_grid_obstacle_box(node_name: String, center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = GridManager.OBSTACLE_LAYER
	body.collision_mask = 0
	body.position = center
	body.set_meta("grid_obstacle", true)
	body.set_meta("grid_obstacle_id", node_name)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	grid_obstacle_root.add_child(body)
	return body

func _untag_grid_group_recursive(node: Node) -> void:
	if node.is_in_group(GridManager.GRID_OBSTACLE_GROUP):
		node.remove_from_group(GridManager.GRID_OBSTACLE_GROUP)
	for ch in node.get_children():
		_untag_grid_group_recursive(ch)

func _create_placeable_visual(data: BuildingData, rotation_deg: int, _footprint: Vector2i) -> Node3D:
	## Fabrique visuelle d'un objet plaçable : réutilise le mobilier existant, le recentre,
	## l'ajuste à l'empreinte en cases puis applique la rotation de la grille.
	var item := {
		"id": data.prop_id if data.prop_id != "" else data.id,
		"type": data.prop_type, "color": data.prop_color, "scale": data.prop_scale,
	}
	var base := _create_room_item_base(item)
	base.name = "Model"
	_untag_grid_group_recursive(base)
	base.position = Vector3.ZERO
	base.scale = Vector3.ONE
	base.rotation_degrees = Vector3(0.0, data.prop_yaw, 0.0)
	var wrapper := Node3D.new()
	wrapper.name = "Placeable_" + data.id
	wrapper.add_child(base)
	var bbox := _local_aabb_under(base, wrapper)
	if bbox.size.x > 0.001 and bbox.size.z > 0.001:
		var cs := grid_manager.cell_size if grid_manager != null else 1.0
		var target_w := maxf(0.1, float(data.width_cells) * cs - 0.14)
		var target_d := maxf(0.1, float(data.length_cells) * cs - 0.14)
		var s := minf(target_w / bbox.size.x, target_d / bbox.size.z)
		s = clampf(s, 0.05, 4.0)
		base.scale = Vector3.ONE * s
		base.position = Vector3(
			-(bbox.position.x + bbox.size.x * 0.5) * s,
			-bbox.position.y * s,
			-(bbox.position.z + bbox.size.z * 0.5) * s
		)
	wrapper.rotation_degrees = Vector3(0.0, float(posmod(rotation_deg, 360)), 0.0)
	return wrapper

func begin_placement(building_id: String) -> bool:
	if placement_manager == null:
		return false
	return placement_manager.begin_place(building_id)

func scan_grid() -> Dictionary:
	if placement_manager == null:
		last_scan_report = {"ok": false, "error_count": 1, "errors": [{"type": "no_manager", "object": "ShopWorld", "path": "ShopWorld", "position": [0.0, 0.0, 0.0], "detail": "PlacementManager absent."}], "checked_objects": 0, "checked_cells": 0}
		return last_scan_report
	last_scan_report = placement_manager.scan_scene()
	print(placement_manager.format_scan_report(last_scan_report))
	return last_scan_report

func _pointer_to_ground(screen_pos: Vector2):
	## Intersection du rayon caméra avec le sol de la pièce sous le pointeur.
	if cam == null:
		return null
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return null
	var t := (0.05 - origin.y) / dir.y
	if t <= 0.0:
		return null
	var p := origin + dir * t
	var y := _floor_y_at(p.x, p.z) + 0.05
	t = (y - origin.y) / dir.y
	if t > 0.0:
		p = origin + dir * t
	return p

func _preview_anchor_for_ground(ground: Vector3) -> Vector2i:
	if placement_manager == null or grid_manager == null:
		return Vector2i.ZERO
	var data := placement_manager.get_active_data()
	var cell := grid_manager.world_to_cell(ground)
	if data == null:
		return cell
	var fp := data.footprint_cells(placement_manager.get_preview_rotation())
	return cell - Vector2i(fp.x / 2, fp.y / 2)

func _handle_placement_input(event: InputEvent) -> bool:
	if placement_manager == null or not placement_manager.is_active():
		return false
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var hit = _pointer_to_ground(mm.position)
		if hit != null:
			placement_manager.set_preview_anchor(_preview_anchor_for_ground(hit))
		get_viewport().set_input_as_handled()
		return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			get_viewport().set_input_as_handled()
			return true
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var hit = _pointer_to_ground(mb.position)
			if hit != null:
				placement_manager.set_preview_anchor(_preview_anchor_for_ground(hit))
			placement_manager.confirm_preview()
			get_viewport().set_input_as_handled()
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			placement_manager.cancel_active()
			get_viewport().set_input_as_handled()
			return true
		get_viewport().set_input_as_handled()
		return true
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_R:
				placement_manager.rotate_preview()
				get_viewport().set_input_as_handled()
				return true
			if k.keycode == KEY_ESCAPE or k.keycode == KEY_BACKSPACE:
				placement_manager.cancel_active()
				get_viewport().set_input_as_handled()
				return true
			if k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
				placement_manager.confirm_preview()
				get_viewport().set_input_as_handled()
				return true
	return false
