class_name ShopWorld
extends "res://scripts/world_placement.gd"
## Scène 3D du monde : caméra isométrique, synchronisation des pièces, aperçu des
## modules, entrées et boucle de rendu.
## Le socle est dans world_base.gd, la boutique dans world_shell.gd, l'extérieur dans
## world_exterior.gd, les pièces dans world_rooms.gd, le mobilier dans world_furniture.gd,
## l'ambiance dans world_atmosphere.gd, la navigation dans world_navigation.gd,
## les personnages dans world_actors.gd et la grille dans world_placement.gd.

const ShopActivity := preload("res://scripts/shop_activity.gd")
var activity := ShopActivity.new()
## Gestes tactiles en cours : index du doigt → position écran. Sert au glisser (pan) et au
## pincement à deux doigts (zoom), sans dépendre de la souris.
signal background_tapped
const TAP_SLOP := 14.0
var _tap_index := -1
var _tap_start := Vector2.ZERO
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
	cam_zoom_target = CAM_HOME_ZOOM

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
		var prop := _create_room_item_base(item)
		prop.position = Vector3(item.local.x, 0.02, item.local.y)
		main_props_root.add_child(prop)
	_apply_flat_shadow_policy(main_props_root)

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
	var ghost := _create_room_item_base(item)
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
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_touch_state()
		dragging = false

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
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.device != InputEvent.DEVICE_ID_EMULATION:
			if not input_locked:
				_try_pick_room(mb.position)
	elif event is InputEventMouseMotion and dragging:
		var mm := event as InputEventMouseMotion
		if input_locked:
			return
		_apply_camera_pan(mm.relative)

func _clear_touch_state() -> void:
	_tap_index = -1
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
		# Une fin de geste interceptée par l'interface ne doit pas laisser de doigt fantôme.
		_touches.erase(event.index)
		_tap_index = event.index if _touches.is_empty() else -1
		_tap_start = event.position
		_touches[event.index] = event.position
	else:
		var tap := _tap_index == event.index and not event.canceled and event.position.distance_to(_tap_start) <= TAP_SLOP
		_tap_index = -1
		_touches.erase(event.index)
		if tap:
			_try_pick_room(event.position)
	_reset_touch_baseline()

func _handle_touch_drag(event: InputEventScreenDrag) -> void:
	if input_locked:
		_clear_touch_state()
		return
	if not _touches.has(event.index):
		return
	if event.index == _tap_index:
		if event.position.distance_to(_tap_start) <= TAP_SLOP:
			return
		_tap_index = -1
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
		background_tapped.emit()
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
