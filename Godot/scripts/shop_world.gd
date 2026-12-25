class_name ShopWorld
extends "res://scripts/world_atmosphere.gd"
## Scène 3D du monde : caméra isométrique, synchronisation des personnages, établis,
## clients et pièces, placement par grille, entrées et boucle de rendu.
## Le socle est dans world_base.gd, la boutique et l'extérieur dans world_shell.gd,
## les pièces et le mobilier dans world_rooms.gd, l'ambiance dans world_atmosphere.gd.

const ShopActivity := preload("res://scripts/shop_activity.gd")
var activity := ShopActivity.new()
var _frame_actors: Array = []
var _frame_actors_valid: bool = false
var _seen_customers: Dictionary = {}
## Obstacles des personnages (murs, mobilier, établis) recalculés quand l'état change.
var _actor_obstacles: Array = []
var _actor_obstacle_key: String = ""
## Mêmes obstacles élargis du rayon des personnages (tests continus et grille de navigation).
var _actor_bounds: Array = []
var _nav_cells: PackedByteArray = PackedByteArray()
var _nav_cols: int = 0
var _nav_rows: int = 0
var _nav_ready: bool = false
var _nav_generation: int = 0
## Gestes tactiles en cours : index du doigt → position écran. Sert au glisser (pan) et au
## pincement à deux doigts (zoom), sans dépendre de la souris.
var _touches: Dictionary = {}
var _touch_mid: Vector2 = Vector2.ZERO
var _touch_spread: float = 0.0
## Dernier cadrage appliqué à la caméra : évite de recalculer look_at à chaque image
## quand la caméra est immobile.
var _cam_applied_target: Vector3 = Vector3.INF
var _cam_applied_size: float = -1.0

func setup(p_game: TycoonGame) -> void:
	game = p_game
	rng.seed = 77219
	# Configuration de la grille logique chargée avant de construire les pièces : le
	# marquage au sol verrouillé lit cell_size dès _sync_rooms(true).
	grid_config = GRID_CONFIG if GRID_CONFIG != null else GridConfig.new()
	for root_name in ["Characters", "Benches", "Customers", "Rooms", "Props", "ModulePreview", "Exterior", "Weather"]:
		var n := Node3D.new()
		n.name = root_name
		add_child(n)
		match root_name:
			"Characters": characters_root = n
			"Benches": benches_root = n
			"Customers": customers_root = n
			"Rooms": rooms_root = n
			"Props": props_root = n
			"ModulePreview": module_preview_root = n
			"Exterior": exterior_root = n
			"Weather": weather_root = n
	_build_environment()
	_build_camera()
	_build_shop_shell()
	_room_module("reception").build_waiting_area(self, self)
	_build_cash_desk_extras()
	_build_shop_level_extras()
	_build_room_colliders()
	_build_exterior()
	_sync_rooms(true)
	_refresh_main_props()
	_sync_benches()
	_sync_workers()
	_update_seats_visibility()
	_sync_all_customers(true)
	_apply_time_of_day(game.time_of_day, true)
	_init_grid_placement()
	game.grid_debug_toggled.connect(_on_grid_debug_toggled)
	game.customer_added.connect(_on_customer_added)
	game.customer_removed.connect(_on_customer_removed)
	game.delivery_paid.connect(activity.on_delivery_paid)
	game.room_updated.connect(_on_room_updated)
	game.room_item_installed.connect(_on_room_item_installed)
	game.bench_added.connect(_on_bench_added)
	game.bench_updated.connect(_on_bench_updated)
	game.cash_desk_updated.connect(_on_cash_desk_updated)
	game.shop_updated.connect(_on_shop_updated)
	game.game_reset.connect(_on_game_reset)
	game.state_changed.connect(_on_state_changed)
	_refresh_actor_obstacles(true)
	activity.sync(self)

func _is_portrait_layout() -> bool:
	if is_inside_tree():
		var vp := get_viewport().get_visible_rect().size
		return vp.y > vp.x
	return true

func _camera_fit() -> float:
	if not _is_portrait_layout():
		return 1.0
	# Conserver la largeur du cadrage 9:16 sur les écrans plus allongés.
	var size := get_viewport().get_visible_rect().size
	return PORTRAIT_CAMERA_FIT * maxf(1.0, size.y * 9.0 / (maxf(1.0, size.x) * 16.0))

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ISO_VIEW_HEIGHT * _camera_fit()
	cam.near = 0.3
	cam.far = 240.0
	add_child(cam)
	cam.current = true
	_update_camera()

func _update_camera() -> void:
	if cam == null:
		return
	var view_size := ISO_VIEW_HEIGHT * cam_zoom * _camera_fit()
	if _cam_applied_target.is_equal_approx(cam_target) and is_equal_approx(_cam_applied_size, view_size):
		return
	_cam_applied_target = cam_target
	_cam_applied_size = view_size
	cam.size = view_size
	cam.position = cam_target + _cam_offset
	cam.look_at(cam_target, Vector3.UP)

func reset_camera() -> void:
	_focus_room_id = ""
	_set_floor_focus("")
	_panel_inset = 0.0
	_panel_bottom_inset = 0.0
	cam_focus_target = CAM_HOME_TARGET
	cam_zoom_target = 1.0

func focus_camera_on(point: Vector3, zoom_level: float = 1.0) -> void:
	## Centre la caméra isométrique sur un point avec un zoom donné (captures, gros plans).
	_focus_room_id = ""
	_set_floor_focus("")
	_panel_inset = 0.0
	_panel_bottom_inset = 0.0
	cam_focus_target = _clamp_cam_xz(point).clamp(CAM_BOUNDS_MIN, CAM_BOUNDS_MAX)
	cam_zoom_target = clampf(zoom_level, CAM_ZOOM_MIN, CAM_ZOOM_MAX)

func set_panel_inset(pixels: float, bottom_pixels: float = 0.0) -> void:
	## Panneau latéral (pixels de large à droite, paysage) et feuille basse (hauteur en
	## pixels, portrait) : le cadrage de la pièce reste dans la zone visible.
	if is_equal_approx(_panel_inset, pixels) and is_equal_approx(_panel_bottom_inset, bottom_pixels):
		return
	_panel_inset = pixels
	_panel_bottom_inset = bottom_pixels
	if _focus_room_id != "":
		focus_room(_focus_room_id)

func _ground_delta(pixels: Vector2, height: float) -> Vector3:
	# Une unité verticale à l'écran couvre plus de sol qu'une unité horizontale
	# à cause de la plongée. Inverser la projection orthographique sur le plan XZ.
	var axes := _ground_axes()
	var scale := height / maxf(1.0, get_viewport().get_visible_rect().size.y)
	var slope := absf(cam.global_basis.z.y)
	return (axes[1] * pixels.x - axes[0] * (pixels.y / slope)) * scale

func _framed_camera_target(base_point: Vector3, zoom_t: float) -> Vector3:
	var offset := Vector2(_panel_inset * 0.5, 0.0)
	if _is_portrait_layout() and _panel_bottom_inset > 0.0:
		offset.y = (_panel_bottom_inset - TOP_BAR_INSET_PX) * 0.5
	return _clamp_cam_xz(base_point + _ground_delta(offset, ISO_VIEW_HEIGHT * zoom_t * _camera_fit()))

func focus_room(room_id: String) -> void:
	var room := game.room_def(room_id)
	if room.is_empty():
		return
	_focus_room_id = room_id
	var is_base := room_id == "reception"
	var zoom_t := 0.86 if is_base else 0.66
	if _is_portrait_layout():
		zoom_t = PORTRAIT_ROOM_ZOOM_MAIN if is_base else PORTRAIT_ROOM_ZOOM_OTHER
	var base := Vector3(room.pos.x, 1.4 if is_base else 0.8, room.pos.y)
	cam_focus_target = _framed_camera_target(base, zoom_t)
	cam_zoom_target = zoom_t
	_set_floor_focus(room_id)

func _refresh_main_props() -> void:
	## Mobilier acheté de l'Accueil (pièce de base à 0, 0, coque map_shop).
	if main_props_root != null and is_instance_valid(main_props_root):
		props_root.remove_child(main_props_root)
		main_props_root.queue_free()
	main_props_root = Node3D.new()
	main_props_root.name = "MainProps"
	props_root.add_child(main_props_root)
	if game == null or game.c.is_empty():
		return
	var owned: Dictionary = game.room_items.get("reception", {})
	for item in game.room_build_items("reception"):
		if not owned.has(item.id):
			continue
		var prop := _create_room_item_prop(item)
		prop.position = Vector3(item.local.x, 0.02, item.local.y)
		main_props_root.add_child(prop)
	_apply_flat_shadow_policy(main_props_root)

# ───────────────────────────── Établis & personnages ─────────────────────────────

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

func _sync_benches() -> void:
	if game == null:
		return
	for bench_id in game.bench_levels.keys():
		var bench_key := str(bench_id)
		var slot := game.slot_def(bench_key)
		if not bench_visuals.has(bench_id) or not is_instance_valid(bench_visuals[bench_id]):
			var node := BenchVisual.new(str(slot.get("label", bench_key)))
			benches_root.add_child(node)
			bench_visuals[bench_id] = node
		var bv: BenchVisual = bench_visuals[bench_id]
		var bench_pos := _slot_world_pos(bench_key)
		var floor_y := _slot_floor_y(bench_key)
		bv.position = Vector3(bench_pos.x, floor_y, bench_pos.y)
		var tier := game.bench_tier(bench_key)
		bv.set_tier(game.bench_tier_index(bench_key), str(tier.name), tier.color)
		_apply_flat_shadow_policy(bv)

var _worker_indices := {}

func _sync_workers() -> void:
	if game == null:
		return
	var desired: Dictionary = {}
	var counts := {"tech": 0, "cashier": 0}
	_worker_indices.clear()
	for emp in game.employees:
		desired[str(emp.id)] = emp
		var role := "cashier" if emp.role_type == "cashier" else "tech"
		_worker_indices[str(emp.id)] = counts[role]
		counts[role] += 1
	if game.bench_staff.values().has(GameContent.FREE_AGENT):
		desired[GameContent.FREE_AGENT] = game._free_agent_employee()
	for id in workers.keys():
		if not desired.has(id) or not is_instance_valid(workers[id]):
			if is_instance_valid(workers[id]):
				workers[id].queue_free()
			workers.erase(id)
	for id in desired.keys():
		if workers.has(id):
			continue
		var emp: Dictionary = desired[id]
		var node: CharacterVisual
		var emp_hash := absi(str(id).hash())
		if str(emp.role_type) == "cashier":
			node = CharacterVisual.new("cashier", 71 + emp_hash % 11, emp_hash % 2 == 0)
		elif id == GameContent.FREE_AGENT:
			node = CharacterVisual.new("manager", 3, false)
		else:
			node = CharacterVisual.new("tech", emp_hash % 997, emp_hash % 3 == 0)
		characters_root.add_child(node)
		node.set_light_tint(_character_tint)
		_ensure_character_fill(node)
		var info := _worker_target(id)
		node.global_position = info.target
		node.rotation.y = PI if (not bool(info.is_cashier) and not bool(info.busy) and str(info.bench_id) != "") else 0.0
		workers[id] = node

func _worker_target(id: String) -> Dictionary:
	var emp := game.employee_by_id(id)
	if emp.is_empty():
		return {"target": GameContent.WORKER_IDLE_POINT, "bench_id": "", "busy": false, "is_cashier": false}
	var tidx := int(_worker_indices.get(id, 0))
	if str(emp.role_type) == "cashier":
		return {"target": GameContent.cashier_stand_point(tidx), "bench_id": "", "busy": game.is_employee_busy(id), "is_cashier": true}
	var busy := game.is_employee_busy(id)
	var bench_id := game._assigned_bench_of(id)
	if busy:
		return {"target": GameContent.tech_counter_point(tidx), "bench_id": bench_id, "busy": true, "is_cashier": false}
	if bench_id != "":
		var work_point := GameContent.bench_work_point(_slot_world_pos(bench_id))
		work_point.y = _slot_floor_y(bench_id)
		return {"target": work_point, "bench_id": bench_id, "busy": false, "is_cashier": false}
	return {"target": GameContent.WORKER_IDLE_POINT + Vector3(tidx * 0.7, 0.0, 0.0), "bench_id": "", "busy": false, "is_cashier": false}

func _sync_all_customers(inside: bool) -> void:
	for id in customer_vis.keys():
		var e = customer_vis[id]
		if e != null and is_instance_valid(e.node):
			e.node.queue_free()
	customer_vis.clear()
	for entry in leaving_customers:
		if is_instance_valid(entry.node):
			entry.node.queue_free()
	leaving_customers.clear()
	for cust in game.customers:
		_ensure_customer_visual(cust, inside)

func _ensure_customer_visual(cust: Dictionary, inside: bool) -> Dictionary:
	if customer_vis.has(cust.id):
		return customer_vis[cust.id]
	var seed_v := absi(str(cust.id).hash()) + (17 if bool(cust.get("female", false)) else 0)
	var node := CharacterVisual.new("customer", seed_v, bool(cust.get("female", false)))
	customers_root.add_child(node)
	node.set_light_tint(_character_tint)
	_ensure_character_fill(node)
	if inside:
		var info := game.customer_target_info(cust)
		node.global_position = info.point
		var seat_idx := int(cust.get("place", {}).get("index", 0))
		node.rotation.y = customer_facing_yaw(bool(info.seated), seat_idx)
	else:
		node.global_position = Vector3(GameContent.SPAWN_OUTSIDE.x + rng.randf_range(-1.7, 1.7), 0.0, GameContent.SPAWN_OUTSIDE.z)
		# Arrivée depuis le sud : regard tourné vers le hall et la boutique (+Z).
		node.rotation.y = PI
	var entry := {"node": node, "entered": inside}
	if not inside:
		# Client encore dehors : il rejoint le hall sans être bousculé par les autres arrivants.
		node.set_meta("entering", true)
	customer_vis[cust.id] = entry
	return entry

func _update_seats_visibility() -> void:
	if game == null:
		return
	var active: int = game.active_seats()
	for i in seat_nodes.size():
		if is_instance_valid(seat_nodes[i]):
			seat_nodes[i].visible = i < active

# ───────────────────────────── Signaux du jeu ─────────────────────────────

func _on_state_changed() -> void:
	_sync_workers()
	_update_seats_visibility()
	_refresh_actor_obstacles()

func _on_bench_added(_bench_id: String) -> void:
	_sync_benches()
	_configure_connectivity_anchors()
	_refresh_actor_obstacles()
	activity.sync(self)

func _on_bench_updated(_bench_id: String) -> void:
	_sync_benches()

func _on_room_updated(room_id: String) -> void:
	if room_id == "reception":
		# L'Accueil est la coque de base : seuls ses modules achetés sont reconstruits.
		_refresh_main_props()
	else:
		floor_markings.erase(room_id)
		if room_nodes.has(room_id) and is_instance_valid(room_nodes[room_id]):
			rooms_root.remove_child(room_nodes[room_id])
			room_nodes[room_id].queue_free()
			room_nodes.erase(room_id)
		var room := game.room_def(room_id)
		if not room.is_empty():
			var node := _build_room_node(room)
			rooms_root.add_child(node)
			room_nodes[room_id] = node
			_apply_room_lighting(_time_params)
	_sync_room_passages()
	_apply_flat_shadow_policy(rooms_root)
	_sync_benches()
	_update_seats_visibility()
	_refresh_actor_obstacles()
	activity.sync(self)
	_refresh_grid_world()

# ─────────────────── Aperçu d'un module : fantôme de la fiche pièce ───────────────────

func _on_room_item_installed(room_id: String, item_id: String) -> void:
	## Le module sélectionné vient d'être installé : son fantôme d'aperçu disparaît,
	## l'objet réel est construit en dur à son emplacement.
	if room_id == _module_preview_room_id and item_id == _module_preview_item_id:
		clear_module_preview()

func set_module_preview(room_id: String, item_id: String) -> void:
	## Fantôme translucide du module non installé sélectionné dans la fiche pièce (avant
	## l'achat) : il montre l'emplacement prévu sans toucher à la caméra ni aux obstacles.
	## Un module installé ou une pièce verrouillée n'affichent aucun fantôme.
	if room_id == _module_preview_room_id and item_id == _module_preview_item_id:
		return
	clear_module_preview()
	if game == null or game.c.is_empty() or room_id == "" or item_id == "":
		return
	if not game.unlocked_rooms.has(room_id) or game.is_room_item_purchased(room_id, item_id):
		return
	var item: Dictionary = game.room_item_def(room_id, item_id)
	var room: Dictionary = game.room_def(room_id)
	if item.is_empty() or room.is_empty():
		return
	if module_preview_root == null or not is_instance_valid(module_preview_root):
		return
	var ghost := _create_room_item_prop(item)
	ghost.name = "ModulePreview_" + item_id
	_untag_grid_group_recursive(ghost)
	var accent: Color = room.get("accent", COL_ACCENT)
	var ghost_mat := _make_module_ghost_material(accent)
	var off_shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var meshes: Array = ghost.find_children("*", "MeshInstance3D", true, false)
	if ghost is MeshInstance3D:
		meshes.append(ghost)
	for raw_mesh in meshes:
		var mi := raw_mesh as MeshInstance3D
		if mi == null:
			continue
		mi.material_override = ghost_mat
		mi.cast_shadow = off_shadow
	for raw_light in ghost.find_children("*", "Light3D", true, false):
		var light := raw_light as Light3D
		if light != null:
			light.visible = false
	# Mesurer le mobilier une fois, avant de le déplacer dans le monde.
	var bounds := GlbFit.aabb_in_parent(ghost)
	var marker := Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z)
	ghost.set_meta("marker_position", marker)
	var lp: Vector2 = item.local
	if room_id == "reception":
		ghost.position = Vector3(lp.x, 0.02, lp.y)
	else:
		var rp: Vector2 = room.get("pos", Vector2.ZERO)
		ghost.position = Vector3(rp.x + lp.x, 0.12, rp.y + lp.y)
	module_preview_root.add_child(ghost)
	_module_preview_room_id = room_id
	_module_preview_item_id = item_id
	_module_preview_ghost = ghost

func clear_module_preview() -> void:
	_module_preview_room_id = ""
	_module_preview_item_id = ""
	if _module_preview_ghost != null and is_instance_valid(_module_preview_ghost):
		if _module_preview_ghost.get_parent() != null:
			_module_preview_ghost.get_parent().remove_child(_module_preview_ghost)
		_module_preview_ghost.queue_free()
	_module_preview_ghost = null

func _make_module_ghost_material(accent: Color) -> ShaderMaterial:
	## Forme translucide du module (shader du fantôme de placement, teinté par la pièce).
	var mat := ShaderMaterial.new()
	mat.shader = MODULE_GHOST_SHADER
	mat.render_priority = 2
	# Teinte soutenue de la pièce (lisible sur sol clair comme sur meuble sombre) et
	# liseré presque blanc pour détacher la silhouette du fantôme.
	var tint := accent.lerp(Color(0.92, 0.98, 1.0), 0.08)
	mat.set_shader_parameter("base_color", Color(tint.r, tint.g, tint.b, 0.54))
	mat.set_shader_parameter("outline_color", Color(0.94, 1.0, 1.0, 0.96))
	mat.set_shader_parameter("outline_power", 1.9)
	mat.set_shader_parameter("outline_strength", 0.9)
	mat.set_shader_parameter("module_preview", true)
	mat.set_shader_parameter("pulse_amount", 0.16)
	mat.set_shader_parameter("pulse_speed", 2.6)
	return mat

func get_module_preview_ghost() -> Node3D:
	return _module_preview_ghost

func module_preview_screen_position() -> Vector2:
	if not is_instance_valid(_module_preview_ghost) or cam == null:
		return Vector2.INF
	var top: Vector3 = _module_preview_ghost.get_meta("marker_position")
	return cam.unproject_position(_module_preview_ghost.to_global(top))

func get_module_preview_item_id() -> String:
	return _module_preview_item_id

func _on_cash_desk_updated(_level: int) -> void:
	## Caisse améliorée : le comptoir principal et le comptoir d'accueil changent d'aspect.
	_build_cash_desk_extras()
	if game != null and game.unlocked_rooms.has("reception"):
		_on_room_updated("reception")

func _on_shop_updated(_level: int) -> void:
	## Boutique améliorée : l'enseigne gagne une étoile dorée par niveau.
	_build_shop_level_extras()

func _on_customer_added(cust: Dictionary) -> void:
	_ensure_customer_visual(cust, false)

func _on_customer_removed(cust: Dictionary, _reason: String) -> void:
	if not customer_vis.has(cust.id):
		return
	var entry: Dictionary = customer_vis[cust.id]
	customer_vis.erase(cust.id)
	if game != null:
		game.set_customer_at_counter(str(cust.get("id", "")), false)
	var node: CharacterVisual = entry.node
	if not is_instance_valid(node):
		return
	node.set_donut(0.0, Color.WHITE, false)
	node.remove_meta("entering")
	node.set_meta("leaving", true)
	# La perte de réputation du client est déjà annoncée par le toast HUD de TycoonGame.
	leaving_customers.append({"node": node, "stage": 0, "timer": 0.0, "exit_x": rng.randf_range(-6.0, -1.0)})

func _on_game_reset() -> void:
	clear_module_preview()
	# Personnages / établis
	for id in workers.keys():
		if is_instance_valid(workers[id]):
			workers[id].queue_free()
	workers.clear()
	for id in bench_visuals.keys():
		if is_instance_valid(bench_visuals[id]):
			bench_visuals[id].queue_free()
	bench_visuals.clear()
	_build_cash_desk_extras()
	_build_shop_level_extras()
	_sync_rooms(true)
	_refresh_main_props()
	_sync_benches()
	_sync_workers()
	_update_seats_visibility()
	_sync_all_customers(true)
	reset_camera()
	_refresh_actor_obstacles(true)
	activity.sync(self)
	# Nouvelle partie / chargement : état appliqué immédiatement, sans fondu.
	_reset_atmosphere_transitions()
	if game != null:
		_apply_time_of_day(game.time_of_day, true)
		if weather != null:
			weather.apply(game.weather, true)
	_refresh_grid_world()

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
	var base := _create_room_item_prop(item)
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

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var fk := event as InputEventKey
		if fk.pressed and not fk.echo and fk.keycode == KEY_F9:
			toggle_grid_debug()
			get_viewport().set_input_as_handled()
			return
	if placement_manager != null and placement_manager.is_active():
		if _handle_placement_input(event):
			return
		if event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventScreenTouch or event is InputEventScreenDrag:
			return
	if event is InputEventScreenTouch:
		_handle_touch_event(event as InputEventScreenTouch)
		return
	if event is InputEventScreenDrag:
		_handle_touch_drag(event as InputEventScreenDrag)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			dragging = mb.pressed and not input_locked
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			if not input_locked:
				_apply_zoom_delta(-0.08)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if not input_locked:
				_apply_zoom_delta(0.08)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if not input_locked:
				_try_pick_room(mb.position)
	elif event is InputEventMouseMotion and dragging:
		var mm := event as InputEventMouseMotion
		if input_locked:
			return
		_apply_camera_pan(mm.relative)

func _clear_touch_state() -> void:
	_touches.clear()
	_touch_mid = Vector2.ZERO
	_touch_spread = 0.0

func _cancel_camera_focus() -> void:
	## Tout déplacement ou zoom manuel rend la main au joueur : la cible automatique d'une
	## pièce ou d'un gros plan n'est plus réappliquée tant qu'aucun focus n'est redemandé.
	if _focus_room_id == "":
		return
	_focus_room_id = ""
	_set_floor_focus("")

func _apply_camera_pan(screen_delta: Vector2) -> void:
	## Pan écran (souris, doigt ou pincement) converti dans le plan du sol isométrique.
	if cam == null or screen_delta.length_squared() < 0.000001:
		return
	cam_focus_target -= _ground_delta(screen_delta, cam.size)
	_clamp_cam_target()
	_cancel_camera_focus()

func _apply_zoom_delta(delta_zoom: float) -> void:
	var next_zoom := clampf(cam_zoom_target + delta_zoom, CAM_ZOOM_MIN, CAM_ZOOM_MAX)
	if is_equal_approx(next_zoom, cam_zoom_target):
		return
	cam_zoom_target = next_zoom
	_cancel_camera_focus()

func _apply_zoom_factor(factor: float) -> void:
	## Pincement : le rapport des distances des deux doigts multiplie le zoom cible.
	if factor <= 0.0 or is_equal_approx(factor, 1.0):
		return
	var next_zoom := clampf(cam_zoom_target * factor, CAM_ZOOM_MIN, CAM_ZOOM_MAX)
	if is_equal_approx(next_zoom, cam_zoom_target):
		return
	cam_zoom_target = next_zoom
	_cancel_camera_focus()

func _touch_metrics() -> Dictionary:
	## Milieu et écartement des deux premiers doigts actifs (index trié pour rester stable).
	var indices := _touches.keys()
	if indices.size() < 2:
		return {}
	indices.sort()
	var a: Vector2 = _touches[indices[0]]
	var b: Vector2 = _touches[indices[1]]
	return {"mid": (a + b) * 0.5, "spread": a.distance_to(b)}

func _reset_touch_baseline() -> void:
	var metrics := _touch_metrics()
	if metrics.is_empty():
		if _touches.size() == 1:
			_touch_mid = _touches.values()[0]
		else:
			_touch_mid = Vector2.ZERO
		_touch_spread = 0.0
		return
	_touch_mid = metrics.mid
	_touch_spread = float(metrics.spread)

func _handle_touch_event(event: InputEventScreenTouch) -> void:
	if input_locked:
		_clear_touch_state()
		return
	if event.pressed:
		_touches[event.index] = event.position
	else:
		_touches.erase(event.index)
	_reset_touch_baseline()

func _handle_touch_drag(event: InputEventScreenDrag) -> void:
	if input_locked:
		_clear_touch_state()
		return
	if not _touches.has(event.index):
		_touches[event.index] = event.position - event.relative
	_touches[event.index] = event.position
	var metrics := _touch_metrics()
	if metrics.is_empty():
		# Glisser à un doigt : la scène suit le doigt.
		var one_mid: Vector2 = event.position
		var delta: Vector2 = (one_mid - _touch_mid) if _touch_mid != Vector2.ZERO else event.relative
		_touch_mid = one_mid
		_touch_spread = 0.0
		if delta.length_squared() > 0.000001:
			_apply_camera_pan(delta)
			get_viewport().set_input_as_handled()
		return
	# Deux doigts ou plus : pincement pour le zoom et déplacement du milieu pour le pan.
	var mid: Vector2 = metrics.mid
	var spread: float = metrics.spread
	if _touch_spread > 0.001 and spread > 0.001:
		_apply_zoom_factor(_touch_spread / spread)
		var mid_delta := mid - _touch_mid
		if mid_delta.length_squared() > 0.000001:
			_apply_camera_pan(mid_delta)
	_touch_mid = mid
	_touch_spread = spread
	get_viewport().set_input_as_handled()

func _ground_axes() -> Array:
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	var right := cam.global_transform.basis.x
	right.y = 0.0
	return [fwd.normalized(), right.normalized()]

func _clamp_cam_xz(point: Vector3) -> Vector3:
	return Vector3(clampf(point.x, CAM_BOUNDS_MIN.x, CAM_BOUNDS_MAX.x), point.y, clampf(point.z, CAM_BOUNDS_MIN.z, CAM_BOUNDS_MAX.z))

func _clamp_cam_target() -> void:
	cam_focus_target = _clamp_cam_xz(cam_focus_target)

func _try_pick_room(screen_pos: Vector2) -> void:
	if cam == null:
		return
	var world := get_world_3d()
	if world == null:
		return
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 160.0, 2)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider = hit.get("collider")
	if collider != null and collider.has_meta("room_id"):
		room_clicked.emit(str(collider.get_meta("room_id")))

func _process_camera(delta: float) -> void:
	if input_locked:
		if dragging:
			dragging = false
		if not _touches.is_empty():
			_clear_touch_state()
	if not input_locked and cam != null:
		var axes := _ground_axes()
		var fwd: Vector3 = axes[0]
		var right: Vector3 = axes[1]
		var pan := Vector3.ZERO
		if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			pan += fwd
		if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			pan -= fwd
		if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			pan += right
		if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			pan -= right
		pan.y = 0.0
		if pan.length_squared() > 0.001:
			cam_focus_target += pan.normalized() * 14.0 * cam_zoom * delta
			_clamp_cam_target()
			_cancel_camera_focus()
	var k := 1.0 - exp(-6.5 * delta)
	cam_target = cam_target.lerp(cam_focus_target, k)
	cam_zoom = lerpf(cam_zoom, cam_zoom_target, k)
	_update_camera()

# ───────────────────────────── Boucle de rendu ─────────────────────────────

func _process(delta: float) -> void:
	if game == null:
		return
	if game.time_of_day != _time_target_mode:
		_apply_time_of_day(game.time_of_day)
	if weather != null and game.weather != weather.current_id:
		weather.apply(game.weather)
	_process_time_transition(delta)
	var actor_delta := delta * clampf(game_speed, 0.1, 8.0)
	_process_camera(delta)
	# Les signaux de la simulation invalident déjà la grille lors d'une construction.
	_collect_frame_actors()
	_frame_actors_valid = true
	_process_workers(actor_delta)
	_process_customers(actor_delta)
	_process_leaving(actor_delta)
	activity.step(self, actor_delta)
	_frame_actors_valid = false
	_process_benches()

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

func _process_workers(delta: float) -> void:
	for id in workers.keys():
		if not workers.has(id):
			continue
		var node = workers[id]
		if not is_instance_valid(node):
			workers.erase(id)
			continue
		var info := _worker_target(id)
		var arrived := _move_character(node, info.target, delta, 4.0)
		var is_cashier: bool = info.is_cashier
		var busy: bool = info.busy
		var bench_id := str(info.bench_id)
		if arrived:
			# Face au comptoir (clients au sud) ou face à l'établi (au nord).
			var face_yaw := PI if (bench_id != "" and not is_cashier and not busy) else 0.0
			node.rotation.y = lerp_angle(node.rotation.y, face_yaw, clampf(delta * 10.0, 0.0, 1.0))
		game.set_worker_at_counter(id, arrived and (is_cashier or busy))
		if bench_id != "":
			game.set_bench_present(bench_id, arrived and not is_cashier and not busy)
		var task := game.get_worker_progress(id)
		var working := false
		var donut := false
		var prog := 0.0
		var col := COL_GREEN
		if str(task.type) != "":
			if str(task.type) == "intake":
				col = COL_CYAN
			elif str(task.type) == "checkout":
				col = COL_GOLD
			if arrived:
				working = true
				donut = true
				prog = float(task.progress)
		node.animate_in_view(cam, delta, not arrived, working, false, 4.0)
		node.set_donut(prog, col, donut)

func customer_facing_yaw(seated: bool, seat_idx: int) -> float:
	# Modèle tourné vers -Z local : PI = face au comptoir et à la pièce (+Z),
	# -PI/2 = sièges du rang ouest face à l'est, 0 = rangée nord face au sud.
	if not seated:
		return PI
	return PI if _seat_faces_north(seat_idx) else 0.0

func _seat_faces_north(seat_idx: int) -> bool:
	var seats := game._seat_targets if game != null else GameContent.seat_points()
	return seat_idx >= 0 and seat_idx < seats.size() and seats[seat_idx].facing == "north"

func _process_customers(delta: float) -> void:
	_seen_customers.clear()
	var seen := _seen_customers
	for cust in game.customers:
		seen[cust.id] = true
		var entry = customer_vis.get(cust.id)
		if entry == null:
			entry = _ensure_customer_visual(cust, false)
		var node: CharacterVisual = entry.node
		if not is_instance_valid(node):
			customer_vis.erase(cust.id)
			continue
		var tinfo: Dictionary = game.customer_target_info(cust)
		if not bool(entry.entered):
			# Les clients attendus à l'extérieur vont directement à leur place.
			var approach: Vector3 = tinfo.point if tinfo.point.z < GameContent.DOOR_WALL_Z else GameContent.LOBBY_POINT
			var at_lobby := _move_character(node, approach, delta, 3.55)
			node.animate_in_view(cam, delta, true, false, false, 3.55)
			node.set_donut(0.0, Color.WHITE, false)
			game.set_customer_at_counter(str(cust.id), false)
			if at_lobby:
				entry.entered = true
				node.remove_meta("entering")
			continue
		var arrived := _customer_walk(node, tinfo.point, delta, 3.55)
		var seated := arrived and bool(tinfo.seated)
		game.set_customer_at_counter(str(cust.id), arrived and bool(tinfo.get("counter", false)))
		if arrived:
			var seat_idx := int(cust.get("place", {}).get("index", 0))
			var face_yaw := customer_facing_yaw(seated, seat_idx)
			if not seated and not tinfo.counter:
				face_yaw = -PI * 0.5
			node.rotation.y = lerp_angle(node.rotation.y, face_yaw, clampf(delta * 9.0, 0.0, 1.0))
		node.animate_in_view(cam, delta, not arrived, false, seated, 3.55)
		node.set_donut(0.0, Color.WHITE, false)
	# Client retiré sans signal (sécurité)
	for id in customer_vis.keys():
		if not seen.has(id):
			_on_customer_removed({"id": id}, "left")

func _process_leaving(delta: float) -> void:
	for i in range(leaving_customers.size() - 1, -1, -1):
		var entry: Dictionary = leaving_customers[i]
		var node: CharacterVisual = entry.node
		if not is_instance_valid(node):
			leaving_customers.remove_at(i)
			continue
		entry.timer = float(entry.timer) + delta
		if float(entry.timer) > 11.0:
			node.queue_free()
			leaving_customers.remove_at(i)
			continue
		if int(entry.stage) == 0:
			var at_lobby := _customer_walk(node, GameContent.LOBBY_POINT, delta, 3.75)
			node.animate_in_view(cam, delta, true, false, false, 3.75)
			if at_lobby:
				entry.stage = 1
		else:
			var exit_target := Vector3(float(entry.exit_x), 0.0, GameContent.EXIT_OUTSIDE.z)
			var at_exit := _move_character(node, exit_target, delta, 3.95)
			node.animate_in_view(cam, delta, not at_exit, false, false, 3.95)
			if at_exit:
				node.queue_free()
				leaving_customers.remove_at(i)

func _process_benches() -> void:
	for bench_id in bench_visuals.keys():
		var bv = bench_visuals[bench_id]
		if not is_instance_valid(bv):
			continue
		var job = game.bench_jobs.get(bench_id)
		var cjob = game.bench_completed.get(bench_id)
		var dev_id := ""
		if job != null:
			dev_id = str(job.device_id)
		elif cjob != null:
			dev_id = str(cjob.device_id)
		if dev_id == "":
			bv.set_device("", "", Color.WHITE)
			bv.remove_meta("shadow_device")
			bv.set_state(false, false)
		else:
			var data := game.device_by_id(dev_id)
			var cat := str(data.get("category", "Smartphone"))
			var cat_col: Color = game.c.category_colors.get(cat, Color(0.4, 0.7, 0.9))
			bv.set_device(dev_id, cat, cat_col)
			if str(bv.get_meta("shadow_device", "")) != dev_id:
				bv.set_meta("shadow_device", dev_id)
				_apply_flat_shadow_policy(bv)
			var present := bool(game.bench_present.get(bench_id, not game.world_attached))
			bv.set_state(job != null and present, cjob != null)
