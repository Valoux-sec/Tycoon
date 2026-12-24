class_name ShopWorld
extends "res://scripts/world_atmosphere.gd"
## Scène 3D du monde : caméra isométrique, synchronisation des personnages, établis,
## clients et pièces, placement par grille, entrées et boucle de rendu.
## Le socle est dans world_base.gd, la boutique et l'extérieur dans world_shell.gd,
## les pièces et le mobilier dans world_rooms.gd, l'ambiance dans world_atmosphere.gd.

var _frame_actors: Array = []
var _frame_actors_valid: bool = false
var _seen_customers: Dictionary = {}
## Gestes tactiles en cours : index du doigt → position écran. Sert au glisser (pan) et au
## pincement à deux doigts (zoom), sans dépendre de la souris.
var _touches: Dictionary = {}
var _touch_mid: Vector2 = Vector2.ZERO
var _touch_spread: float = 0.0

func setup(p_game: TycoonGame) -> void:
	game = p_game
	rng.seed = 77219
	# Configuration de la grille logique chargée avant de construire les pièces : le
	# marquage au sol verrouillé lit cell_size dès _sync_rooms(true).
	grid_config = GRID_CONFIG if GRID_CONFIG != null else GridConfig.new()
	for root_name in ["Characters", "Benches", "Customers", "Rooms", "Props", "Exterior", "Weather"]:
		var n := Node3D.new()
		n.name = root_name
		add_child(n)
		match root_name:
			"Characters": characters_root = n
			"Benches": benches_root = n
			"Customers": customers_root = n
			"Rooms": rooms_root = n
			"Props": props_root = n
			"Exterior": exterior_root = n
			"Weather": weather_root = n
	_build_environment()
	_build_camera()
	_build_shop_shell()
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
	game.repair_paid.connect(_on_repair_paid)
	game.room_updated.connect(_on_room_updated)
	game.bench_added.connect(_on_bench_added)
	game.bench_updated.connect(_on_bench_updated)
	game.cash_desk_updated.connect(_on_cash_desk_updated)
	game.shop_updated.connect(_on_shop_updated)
	game.game_reset.connect(_on_game_reset)
	game.state_changed.connect(_on_state_changed)

func _is_portrait_layout() -> bool:
	if is_inside_tree():
		var vp := get_viewport().get_visible_rect().size
		return vp.y > vp.x
	return true

func _camera_fit() -> float:
	return PORTRAIT_CAMERA_FIT if _is_portrait_layout() else 1.0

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
	cam.size = ISO_VIEW_HEIGHT * cam_zoom * _camera_fit()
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

func focus_room(room_id: String) -> void:
	var room := game.room_def(room_id)
	if room.is_empty():
		return
	_focus_room_id = room_id
	var zoom_t := 0.86 if room_id == "main_workshop" else 0.66
	if _is_portrait_layout():
		zoom_t = PORTRAIT_ROOM_ZOOM_MAIN if room_id == "main_workshop" else PORTRAIT_ROOM_ZOOM_OTHER
	var base := Vector3(room.pos.x, 0.5, room.pos.y + 0.15)
	var portrait := _is_portrait_layout()
	var vis_h := ISO_VIEW_HEIGHT * zoom_t * _camera_fit()
	var view_h := maxf(1.0, get_viewport().get_visible_rect().size.y)
	# Paysage : panneau latéral à droite → glisser la scène vers la gauche.
	var shift := (0.0 if portrait else (_panel_inset / view_h) * vis_h)
	# Portrait : feuille basse → remonter la pièce au centre de la bande visible entre la
	# barre supérieure et le haut du panneau (sinon elle passe sous le panneau).
	var lift := 0.0
	if portrait and _panel_bottom_inset > 0.0:
		var lift_px := maxf(0.0, (_panel_bottom_inset - TOP_BAR_INSET_PX) * 0.5)
		lift = (lift_px / view_h) * vis_h
	# Droite et bas de l'écran de la caméra isométrique, projetés au sol.
	var screen_right := Vector3(ISO_OFFSET.z, 0.0, -ISO_OFFSET.x).normalized()
	var screen_down := Vector3(ISO_OFFSET.x, 0.0, ISO_OFFSET.z).normalized()
	cam_focus_target = _clamp_cam_xz(base + screen_right * shift + screen_down * lift)
	cam_focus_target.y = CAM_PAN_Y
	cam_zoom_target = zoom_t
	_set_floor_focus(room_id)

func _refresh_main_props() -> void:
	if main_props_root != null and is_instance_valid(main_props_root):
		props_root.remove_child(main_props_root)
		main_props_root.queue_free()
	main_props_root = Node3D.new()
	main_props_root.name = "MainProps"
	props_root.add_child(main_props_root)
	var owned: Dictionary = game.room_items.get("main_workshop", {})
	for item in game.room_build_items("main_workshop"):
		if str(item.id) == "workbench" or not owned.has(item.id):
			continue
		var prop := _create_room_item_prop(item)
		prop.position = Vector3(item.local.x, 0.02, item.local.y)
		main_props_root.add_child(prop)

# ───────────────────────────── Établis & personnages ─────────────────────────────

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
		var floor_y := 0.0 if str(slot.get("gating_room", "")) == "main_workshop" else 0.11
		bv.position = Vector3(slot.pos.x, floor_y, slot.pos.y)
		var tier := game.bench_tier(bench_key)
		bv.set_tier(game.bench_tier_index(bench_key), str(tier.name), tier.color)

func _sync_workers() -> void:
	if game == null:
		return
	var desired: Dictionary = {}
	for emp in game.employees:
		desired[str(emp.id)] = emp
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
		var info := _worker_target(id)
		node.global_position = info.target
		node.rotation.y = PI if (not bool(info.is_cashier) and not bool(info.busy) and str(info.bench_id) != "") else 0.0
		workers[id] = node

func _worker_target(id: String) -> Dictionary:
	var emp := game.employee_by_id(id)
	if emp.is_empty():
		return {"target": GameContent.WORKER_IDLE_POINT, "bench_id": "", "busy": false, "is_cashier": false}
	if str(emp.role_type) == "cashier":
		var cashiers := game.cashier_employees()
		var idx := 0
		for i in cashiers.size():
			if cashiers[i].get("id", "") == id:
				idx = i
				break
		return {"target": GameContent.cashier_stand_point(idx), "bench_id": "", "busy": game.is_employee_busy(id), "is_cashier": true}
	var tidx := 0
	if id != GameContent.FREE_AGENT:
		var techs := game.tech_employees()
		for i in techs.size():
			if techs[i].get("id", "") == id:
				tidx = i
				break
	var busy := game.is_employee_busy(id)
	var bench_id := game._assigned_bench_of(id)
	if busy:
		return {"target": GameContent.tech_counter_point(tidx), "bench_id": bench_id, "busy": true, "is_cashier": false}
	if bench_id != "":
		var slot := game.slot_def(bench_id)
		var work_point := GameContent.bench_work_point(slot.pos)
		if str(slot.get("gating_room", "")) != "main_workshop":
			work_point.y = 0.11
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
	if inside:
		var info := game.customer_target_info(cust)
		node.global_position = info.point
		var seat_idx := int(cust.get("place", {}).get("index", 0))
		node.rotation.y = customer_facing_yaw(bool(info.seated), seat_idx)
	else:
		node.global_position = Vector3(GameContent.SPAWN_OUTSIDE.x + rng.randf_range(-2.2, 2.2), 0.0, GameContent.SPAWN_OUTSIDE.z)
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

func _on_bench_added(_bench_id: String) -> void:
	_sync_benches()
	_configure_connectivity_anchors()

func _on_bench_updated(_bench_id: String) -> void:
	_sync_benches()

func _on_room_updated(room_id: String) -> void:
	if room_id == "main_workshop":
		_refresh_main_props()
	else:
		floor_markings.erase(room_id)
		if room_nodes.has(room_id) and is_instance_valid(room_nodes[room_id]):
			rooms_root.remove_child(room_nodes[room_id])
			room_nodes[room_id].queue_free()
		var room := game.room_def(room_id)
		if not room.is_empty():
			var node := _build_room_node(room)
			rooms_root.add_child(node)
			room_nodes[room_id] = node
	_sync_benches()
	_update_seats_visibility()
	_refresh_grid_world()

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
	leaving_customers.append({"node": node, "stage": 0, "timer": 0.0, "exit_x": rng.randf_range(-6.0, 6.0)})

func _on_repair_paid(_bench_id: String, payout: float, rep: float, _xp: int, _customer_name: String, _device_name: String) -> void:
	## Les gains de réparation restent lisibles en HUD 2D (notification), sans texte 3D flottant.
	if game == null:
		return
	game._toast("Réparation : +%d € · +%s rép." % [int(round(payout)), game.fmt_num(rep, 1)], "reward")

func _on_game_reset() -> void:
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
		var gating_room := str(slot.get("gating_room", ""))
		if gating_room == "":
			gating_room = grid_manager.get_zone_id(bench_cells.position)
		if gating_room == "" or not game.unlocked_rooms.has(gating_room):
			continue
		grid_manager.add_footprint_anchor_rect("workbench_" + sid, str(slot.get("label", "Établi " + sid)), gating_room, bench_cells)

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
		var sp: Vector2 = slot.pos
		_add_grid_obstacle_box("GridLegacyBench_%s" % str(slot.id), Vector3(sp.x, 0.45, sp.y), Vector3(2.0, 0.9, 1.1))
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
	var axes := _ground_axes()
	cam_focus_target -= axes[1] * screen_delta.x * 0.03 * cam_zoom
	cam_focus_target += axes[0] * screen_delta.y * 0.03 * cam_zoom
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
	cam_focus_target.y = CAM_PAN_Y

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
	_collect_frame_actors()
	_frame_actors_valid = true
	_process_workers(actor_delta)
	_process_customers(actor_delta)
	_process_leaving(actor_delta)
	_frame_actors_valid = false
	_process_benches()

func _floor_y_at(x: float, z: float) -> float:
	## Hauteur du sol sous (x, z) : atelier principal à 0, pièces annexes surélevées à 0,11.
	if absf(x) <= 7.05 and absf(z) <= 4.05:
		return 0.0
	if game != null:
		for room in game.c.rooms:
			if str(room.id) == "main_workshop":
				continue
			var rp: Vector2 = room.pos
			if absf(x - rp.x) <= 7.0 and absf(z - rp.y) <= 4.0:
				return 0.11
	return 0.0

func _in_main_shop(x: float, z: float) -> bool:
	return x > -6.95 and x < 6.95 and z > -4.0 and z < 3.95

func _actor_blocked(point: Vector3) -> bool:
	var p := Vector2(point.x, point.z)
	for raw in ACTOR_MAIN_OBSTACLES:
		if (raw as Rect2).grow(ACTOR_RADIUS).has_point(p):
			return true
	return false

func _blocking_obstacle(point: Vector3) -> Rect2:
	var p := Vector2(point.x, point.z)
	for raw in ACTOR_MAIN_OBSTACLES:
		var r := raw as Rect2
		if r.grow(ACTOR_RADIUS).has_point(p):
			return r
	return Rect2()

func _blocked_exit_dir(point: Vector3) -> Vector3:
	## Direction la plus courte pour sortir des obstacles qui contiennent déjà le point.
	var p := Vector2(point.x, point.z)
	var best_dist := INF
	var best_dir := Vector3.ZERO
	for raw in ACTOR_MAIN_OBSTACLES:
		var r := (raw as Rect2).grow(ACTOR_RADIUS)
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

func _resolve_actor_step(node: CharacterVisual, flat_pos: Vector3, flat_target: Vector3, dir: Vector3, step: float, check_main: bool) -> Vector3:
	## Avance d'un pas ; si un obstacle (comptoir, mur) bloque, glisse le long de son bord
	## au lieu de le traverser. La direction de glissement est mémorisée tant que le pas
	## direct reste bloqué : sans cela le personnage oscille devant l'obstacle.
	var candidate := flat_pos + dir * step
	if not check_main:
		node.remove_meta("actor_slide")
		return candidate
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

func _separate_actor(node: CharacterVisual, next: Vector3, check_main: bool) -> Vector3:
	## Garde une distance minimale entre personnages : pas de superposition ni de passage
	## au travers d'un voisin (file d'attente, croisements à l'accueil).
	# Les clients sortants ou encore dehors ne bloquent personne et ne sont pas poussés.
	if node.has_meta("leaving") or node.has_meta("entering"):
		return next
	var push := Vector3.ZERO
	if not _frame_actors_valid:
		_collect_frame_actors()
	for raw_other in _frame_actors:
		var other: CharacterVisual = raw_other
		if other == node or not is_instance_valid(other) or other.has_meta("leaving") or other.has_meta("entering"):
			continue
		var op := other.global_position
		var dx := next.x - op.x
		var dz := next.z - op.z
		var d2 := dx * dx + dz * dz
		if d2 >= ACTOR_MIN_DIST * ACTOR_MIN_DIST:
			continue
		var d := sqrt(d2)
		var away := Vector3(dx / d, 0.0, dz / d) if d > 0.001 else Vector3(1.0, 0.0, 0.0)
		push += away * (ACTOR_MIN_DIST - d)
	if push.length_squared() > 0.0000001:
		var cand := next + push.limit_length(0.18)
		if not check_main or not _actor_blocked(cand):
			return cand
	return next

func _move_character(node: CharacterVisual, target: Vector3, delta: float, speed: float) -> bool:
	if not is_instance_valid(node):
		return true
	var pos := node.global_position
	var flat_pos := Vector3(pos.x, 0.0, pos.z)
	var flat_target := Vector3(target.x, 0.0, target.z)
	var dist := flat_pos.distance_to(flat_target)
	var y_k := clampf(delta * 12.0, 0.0, 1.0)
	if dist > 0.07:
		var step := minf(dist, speed * delta)
		var dir := (flat_target - flat_pos) / dist
		# Les clients respectent toujours les obstacles de l'accueil ; les employés les
		# respectent dans l'atelier principal (les trajets vers les annexes restent libres).
		var check_main: bool = node.style == "customer" or (_in_main_shop(pos.x, pos.z) and _in_main_shop(target.x, target.z))
		var next := _resolve_actor_step(node, flat_pos, flat_target, dir, step, check_main)
		next = _separate_actor(node, next, check_main)
		# La hauteur suit le sol de la zone traversée (annexes surélevées, atelier principal, extérieur).
		node.global_position = Vector3(next.x, lerpf(pos.y, _floor_y_at(next.x, next.z), y_k), next.z)
		if next.distance_squared_to(flat_pos) > 0.0000001:
			var desired_yaw := atan2(-dir.x, -dir.z)
			node.rotation.y = lerp_angle(node.rotation.y, desired_yaw, clampf(delta * 11.0, 0.0, 1.0))
		return next.distance_to(flat_target) <= 0.07
	node.global_position = Vector3(flat_target.x, lerpf(pos.y, _floor_y_at(flat_target.x, flat_target.z), y_k), flat_target.z)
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
		node.animate(delta, not arrived, working, false, 4.0)
		node.set_donut(prog, col, donut)

func customer_facing_yaw(seated: bool, seat_idx: int) -> float:
	# Modèle tourné vers -Z local : PI = face au comptoir et à la pièce (+Z),
	# -PI/2 = sièges du rang ouest face à l'est, 0 = rangée nord face au sud.
	if not seated:
		return PI
	return -PI * 0.5 if seat_idx < 7 else 0.0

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
		if not bool(entry.entered):
			var at_lobby := _move_character(node, GameContent.LOBBY_POINT, delta, 3.55)
			node.animate(delta, true, false, false, 3.55)
			node.set_donut(0.0, Color.WHITE, false)
			game.set_customer_at_counter(str(cust.id), false)
			if at_lobby:
				entry.entered = true
				node.remove_meta("entering")
			continue
		var tinfo: Dictionary = game.customer_target_info(cust)
		var arrived := _customer_walk(node, tinfo.point, delta, 3.55)
		var seated := arrived and bool(tinfo.seated)
		game.set_customer_at_counter(str(cust.id), arrived and bool(tinfo.get("counter", false)))
		if arrived:
			var seat_idx := int(cust.get("place", {}).get("index", 0))
			var face_yaw := customer_facing_yaw(seated, seat_idx)
			node.rotation.y = lerp_angle(node.rotation.y, face_yaw, clampf(delta * 9.0, 0.0, 1.0))
		node.animate(delta, not arrived, false, seated, 3.55)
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
		if int(entry.stage) == 0:
			var at_lobby := _customer_walk(node, GameContent.LOBBY_POINT, delta, 3.75)
			node.animate(delta, true, false, false, 3.75)
			if at_lobby:
				entry.stage = 1
		else:
			var exit_target := Vector3(float(entry.exit_x), 0.0, GameContent.EXIT_OUTSIDE.z)
			var at_exit := _move_character(node, exit_target, delta, 3.95)
			node.animate(delta, not at_exit, false, false, 3.95)
			if at_exit or float(entry.timer) > 11.0:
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
			bv.set_state(false, false)
		else:
			var data := game.device_by_id(dev_id)
			var cat := str(data.get("category", "Smartphone"))
			var cat_col: Color = game.c.category_colors.get(cat, Color(0.4, 0.7, 0.9))
			bv.set_device(dev_id, cat, cat_col)
			var present := bool(game.bench_present.get(bench_id, not game.world_attached))
			bv.set_state(job != null and present, cjob != null)
