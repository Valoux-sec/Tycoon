extends SceneTree
## Tests headless du Grid Placement System (données pures + monde réel + HUD + sauvegarde).
## Lancement :
##   godot --headless --path Godot --script res://tests/grid_placement_test.gd

const TEST_SAVE := "user://grid_placement_test.json"
const TEST_V1_SAVE := "user://grid_placement_v1_test.json"
const TEST_WORLD_SAVE := "user://grid_placement_world_test.json"
const SAVE_FILES := [TEST_SAVE, TEST_V1_SAVE, TEST_WORLD_SAVE]

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  [OK]   " + msg)
	else:
		failures += 1
		printerr("  [FAIL] " + msg)


func _cleanup_test_saves() -> void:
	## Supprime tous les fichiers du test et leurs artefacts : .bak, .tmp, .migration-v*, .unreadable-*, .restore.*
	var paths: Array[String] = []
	for base in SAVE_FILES:
		paths.append(base)
		paths.append(base + ".bak")
		paths.append(base + ".tmp")
		paths.append(base + ".bak.tmp")
	for p in paths:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for base in SAVE_FILES:
		var base_name: String = str(base).get_file()
		for fname in dir.get_files():
			if fname == base_name or fname.begins_with(base_name + "."):
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://".path_join(fname)))

func _save_leftovers() -> Array:
	var leftovers: Array = []
	var dir := DirAccess.open("user://")
	if dir == null:
		return leftovers
	for base in SAVE_FILES:
		var base_name: String = str(base).get_file()
		for fname in dir.get_files():
			if (fname == base_name or fname.begins_with(base_name + ".")) and not leftovers.has(fname):
				leftovers.append(fname)
	leftovers.sort()
	return leftovers


func _run() -> void:
	print("=== Tests Grid Placement System — Electronics Repair Tycoon (Godot) ===")
	var real_save := "user://savegame.json"
	var real_save_before := FileAccess.get_file_as_string(real_save) if FileAccess.file_exists(real_save) else ""
	TycoonGame.save_path = TEST_SAVE
	_cleanup_test_saves()
	_test_catalog_and_dimensions()
	_test_grid_config_and_debug_overlay()
	await _test_scene_obstacle_wall_and_rotations()
	await _test_validator_preview_move_remove_scan()
	_test_game_rules_access_connectivity_constraints()
	await _test_save_load_and_v1_migration()
	await _test_real_world_and_hud()
	_cleanup_test_saves()
	var leftovers := _save_leftovers()
	check(leftovers.is_empty(), "ménage : aucune copie .bak/.tmp/.migration laissée par les tests (%s)" % ("aucune" if leftovers.is_empty() else ", ".join(leftovers)))
	var real_save_after := FileAccess.get_file_as_string(real_save) if FileAccess.file_exists(real_save) else ""
	check(real_save_after == real_save_before, "vraie sauvegarde du joueur inchangée (savegame.json)")
	print("=== %d vérifications, %d échec(s) ===" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ───────────────────────────── Utilitaires de test ─────────────────────────────

func _codes_has(res: Dictionary, code: String) -> bool:
	var codes: Array = res.get("codes", [])
	return codes.has(code)


func _valid(res: Dictionary) -> bool:
	return bool(res.get("valid", false))


func _reasons(res: Dictionary) -> String:
	var reasons: Array = res.get("reasons", [])
	return " | ".join(reasons)


func _cell_set(cells: Array) -> Array:
	var out: Array = []
	for c in cells:
		if c is Vector2i:
			out.append("%d,%d" % [(c as Vector2i).x, (c as Vector2i).y])
	out.sort()
	return out


func _cells_array(coords: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in coords:
		out.append(c as Vector2i)
	return out


func _strings_array(values: Array) -> Array[String]:
	var out: Array[String] = []
	for v in values:
		out.append(str(v))
	return out


func _new_rule_grid() -> GridManager:
	var g := GridManager.new()
	g.configure(Vector2.ZERO, 12, 8, 1.0)
	g.add_zone("salle", Rect2i(0, 0, 8, 8), "interior", true)
	g.add_zone("verrou", Rect2i(8, 0, 4, 8), "interior", false)
	g.add_entry_anchor("entry_salle", "Entrée salle", "salle", Vector2i(1, 4))
	g.add_footprint_anchor_rect("comptoir", "Comptoir", "salle", Rect2i(7, 3, 1, 2))
	return g


func _make_data(id: String, w: int, l: int, opts: Dictionary = {}) -> BuildingData:
	var d := BuildingData.new()
	d.id = id
	d.display_name = str(opts.get("name", id))
	d.description = "Test " + id
	d.width_cells = w
	d.length_cells = l
	d.height = float(opts.get("height", 1.0))
	d.safety_margin = float(opts.get("margin", 0.0))
	d.min_distance_cells = int(opts.get("min_distance", 0))
	if opts.has("rotations"):
		var rots: Array[int] = []
		for r in opts.rotations:
			rots.append(int(r))
		d.allowed_rotations = rots
	var zones: Array[String] = []
	if opts.has("zones"):
		for z in opts.zones:
			zones.append(str(z))
	else:
		zones.append("interior")
		zones.append("exterior")
	d.allowed_zones = zones
	d.cost = float(opts.get("cost", 0.0))
	d.prop_type = "plant"
	d.prop_id = id
	return d


func _test_visual(data: BuildingData, rotation_deg: int, footprint: Vector2i) -> Node3D:
	if data != null and data.id == "fail_visual":
		return null
	var w := Node3D.new()
	w.name = "TV_" + str(data.id)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(maxf(0.2, float(footprint.x) * 0.8), maxf(0.2, data.height), maxf(0.2, float(footprint.y) * 0.8))
	mi.mesh = box
	mi.position = Vector3(0, box.size.y * 0.5, 0)
	w.add_child(mi)
	w.rotation_degrees.y = float(posmod(rotation_deg, 360))
	return w


func _fresh_grid(with_wall: bool = true) -> GridManager:
	var grid := GridManager.new()
	grid.configure(Vector2.ZERO, 24, 16, 1.0)
	grid.add_zone("main", Rect2i(0, 0, 18, 12), "interior", true)
	grid.add_zone("locked_room", Rect2i(18, 0, 4, 12), "interior", false)
	grid.add_zone("yard", Rect2i(0, 12, 22, 4), "exterior", true)
	if with_wall:
		grid.add_obstacle_cells("wall_test", Rect2i(0, 0, 1, 12), "test_wall")
	return grid


func _new_game(p_seed: int) -> TycoonGame:
	var g := TycoonGame.new()
	g.name = "GridTestGame"
	root.add_child(g)
	g.setup(p_seed)
	g.start_fresh(false)
	return g


func _new_manager(p_game: TycoonGame, p_grid: GridManager) -> PlacementManager:
	var pm := PlacementManager.new()
	pm.name = "TestPlacementManager"
	root.add_child(pm)
	pm.setup(p_game, p_grid, Callable(self, "_test_visual"))
	return pm


func _make_touch_event(index: int, pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	return ev


func _make_drag_event(index: int, pos: Vector2, relative: Vector2) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	ev.relative = relative
	return ev


func _sync_camera_pose(world: ShopWorld) -> void:
	world.cam_target = world.cam_focus_target
	world.cam_zoom = world.cam_zoom_target
	world._update_camera()


func _focus_camera_on_room(world: ShopWorld, room_id: String) -> void:
	world.reset_camera()
	_sync_camera_pose(world)
	world.focus_room(room_id)


func _camera_focus_visual(world: ShopWorld, room_id: String, active: bool) -> bool:
	## Vérifie le focus de pièce : identifiant et cadre de sélection RoomSelectionOutline.
	var outline: Node3D = world.get_selection_outline()
	var expected_id := room_id if active else ""
	return world._focus_room_id == expected_id and outline != null and outline.visible == active


func _find_error(report: Dictionary, error_type: String) -> Dictionary:
	for e in report.get("errors", []):
		if typeof(e) == TYPE_DICTIONARY and str((e as Dictionary).get("type", "")) == error_type:
			return e as Dictionary
	return {}


func _has_error_type(report: Dictionary, error_type: String) -> bool:
	return not _find_error(report, error_type).is_empty()


func _find_valid_anchor(pm: PlacementManager, data: BuildingData, rotation_deg: int = 0, zone_filter: String = "") -> Vector2i:
	var g := pm.grid
	for z in g.rows:
		for x in g.cols:
			var coord := Vector2i(x, z)
			var cell := g.get_cell(coord)
			if cell == null:
				continue
			if zone_filter != "" and cell.zone_id != zone_filter:
				continue
			if cell.state != GridManager.STATE_FREE:
				continue
			var res := pm.validate_placement(data, coord, rotation_deg)
			if _valid(res):
				return coord
	return Vector2i(-999, -999)


func _visual_for(pm: PlacementManager, uid: String) -> Node3D:
	for ch in pm.objects_root.get_children():
		if ch.is_queued_for_deletion() or not (ch is Node3D):
			continue
		if str(ch.get_meta("placement_uid", "")) == uid:
			return ch as Node3D
	return null


func _print_scan_if_bad(report: Dictionary, label: String) -> void:
	if not bool(report.get("ok", false)):
		print("    [scan %s] %d erreur(s) :" % [label, int(report.get("error_count", 0))])
		for e in report.get("errors", []):
			print("      ", e)


# ───────────────────────────── 1. Catalogue & dimensions ─────────────────────────────

func _test_catalog_and_dimensions() -> void:
	print("[1] BuildingData, catalogue et calcul d'empreinte")
	check(BuildingCatalog.load_errors().is_empty(), "catalogue : ressources .tres chargées sans erreur (%s)" % str(BuildingCatalog.load_errors()))
	var all := BuildingCatalog.all()
	check(all.size() == 5, "catalogue : 5 bâtiments déclarés (plante, banc, présentoir, kiosque, caisse)")
	check(BuildingCatalog.has("deco_plant") and BuildingCatalog.has("waiting_bench") and BuildingCatalog.has("display_shelf") and BuildingCatalog.has("outdoor_kiosk") and BuildingCatalog.has("cash_register"), "catalogue : identifiants attendus présents")
	var plant := BuildingCatalog.by_id("deco_plant")
	var bench := BuildingCatalog.by_id("waiting_bench")
	var shelf := BuildingCatalog.by_id("display_shelf")
	var kiosk := BuildingCatalog.by_id("outdoor_kiosk")
	check(plant != null and plant.width_cells == 1 and plant.length_cells == 1 and plant.allowed_zones.has("interior") and plant.allowed_zones.has("exterior"), "plante : 1×1, intérieur et extérieur")
	check(bench != null and bench.footprint_cells(0) == Vector2i(2, 1) and bench.footprint_cells(90) == Vector2i(1, 2), "banc : 2×1, rotation 90° → 1×2")
	check(shelf != null and shelf.footprint_cells(0) == Vector2i(1, 2) and shelf.footprint_cells(90) == Vector2i(2, 1) and shelf.footprint_cells(180) == Vector2i(1, 2) and shelf.footprint_cells(270) == Vector2i(2, 1), "présentoir non carré 1×2 : les 4 rotations recalculent l'empreinte")
	check(kiosk != null and kiosk.allowed_zones.size() == 1 and kiosk.allowed_zones.has("exterior") and kiosk.allowed_rotations.size() == 2 and kiosk.allowed_rotations.has(0) and kiosk.allowed_rotations.has(180), "kiosque : extérieur uniquement, rotations 0° et 180°")

	var rect23 := _make_data("rect23", 2, 3)
	check(rect23.footprint_cells(-90) == Vector2i(3, 2) and rect23.footprint_cells(360) == Vector2i(2, 3) and rect23.footprint_cells(450) == Vector2i(3, 2), "2×3 : rotations normalisées (360° = 0°, 450° = 90°, -90° = 270°)")
	check(rect23.footprint_rect(Vector2i(4, 2), 90) == Rect2i(4, 2, 3, 2), "2×3 à 90° : Rect2i(4, 2, 3, 2)")
	check(rect23.footprint_rect(Vector2i(4, 2), 270) == Rect2i(4, 2, 3, 2), "2×3 à 270° : Rect2i(4, 2, 3, 2)")
	check(not rect23.rotation_allowed(45) and not rect23.rotation_allowed(135) and rect23.rotation_allowed(0), "rotations hors pas de 90° refusées")

	var m := _make_data("margin_check", 1, 1, {"margin": 1.0})
	check(m.margin_cells(1.0) == 1 and m.expanded_rect(Vector2i(5, 5), 0, 1.0) == Rect2i(4, 4, 3, 3), "marge de sécurité 1 m : empreinte élargie d'une case autour")
	var m_half := _make_data("margin_half", 1, 1, {"margin": 0.5})
	check(m_half.margin_cells(1.0) == 1 and m_half.safety_margin > 0.0, "marge 0,5 m : arrondie à 1 case (ceil)")
	check(not _make_data("", 1, 1).is_valid_config() and not _make_data("bad", 0, 1).is_valid_config(), "configuration invalide détectée (id vide ou dimension nulle)")


func _test_grid_config_and_debug_overlay() -> void:
	print("[1b] GridConfig indépendante du sol + overlay de la grille logique")
	check(FileAccess.file_exists("res://data/grid/grid_config.tres"), "config grille : resource data/grid/grid_config.tres présente")
	var res := load("res://data/grid/grid_config.tres") as GridConfig
	check(res != null and is_equal_approx(res.cell_size, 1.0) and res.grid_origin == Vector2(-35, -4), "config grille : cell_size 1,0 m et grid_origin (-35, -4) lus depuis la ressource")
	var cfg := GridConfig.new()
	check(is_equal_approx(cfg.cell_size, GridConfig.DEFAULT_CELL_SIZE) and cfg.grid_origin == GridConfig.DEFAULT_GRID_ORIGIN and is_equal_approx(cfg.sanitized_cell_size(), 1.0), "config grille : valeurs par défaut (1,0 m ; origine -35, -4)")
	cfg.cell_size = 0.0
	check(is_equal_approx(cfg.sanitized_cell_size(), GridConfig.DEFAULT_CELL_SIZE), "config grille : taille nulle rejetée au profit du défaut")
	var content := {"rooms": [
		{"id": "atelier", "pos": Vector2(0, 0), "exterior": false},
		{"id": "parcelle", "pos": Vector2(-14, 0), "exterior": true},
	]}
	var custom := GridConfig.new()
	custom.cell_size = 0.5
	custom.grid_origin = Vector2(-21, -4)
	var grid := GridManager.new()
	grid.configure_from_content(content, {"atelier": true}, custom)
	check(grid.cols == 56 and grid.rows == 16 and grid.cells.size() == 896 and is_equal_approx(grid.cell_size, 0.5) and grid.origin == Vector2(-21, -4), "grille logique : 56×16 cases de 0,5 m à l'origine (-21, -4) depuis GridConfig (896 cellules)")
	check(grid.config_warnings.is_empty(), "grille logique : configuration 0,5 m alignée sans avertissement")
	var atelier_cell := grid.get_cell(grid.world_to_cell(Vector3(0, 0, 0)))
	var parcel_cell := grid.get_cell(grid.world_to_cell(Vector3(-14, 0, 0)))
	check(atelier_cell != null and atelier_cell.zone_id == "atelier" and atelier_cell.state == GridManager.STATE_FREE and parcel_cell != null and parcel_cell.zone_id == "parcelle" and parcel_cell.zone_type == "exterior" and parcel_cell.state == GridManager.STATE_RESERVED and parcel_cell.occupant_kind == GridManager.KIND_LOCKED, "grille logique : pièces de 14×8 m converties en 28×16 cases de 0,5 m, verrouillage conservé")
	var overlay := GridDebugOverlay.new()
	overlay.rebuild(grid)
	var snap := overlay.get_config_snapshot()
	check(not overlay.visible and int(snap.get("cells", 0)) == 896 and int(snap.get("free_cells", 0)) > 0 and int(snap.get("locked_cells", 0)) > 0 and int(snap.get("line_segments", 0)) > 0 and is_equal_approx(float(snap.get("cell_size", 0.0)), 0.5) and Rect2(snap.get("bounds", Rect2())) == Rect2(-21, -4, 28, 8), "overlay debug : grille logique 56×16 à l'échelle 0,5 m dessinée depuis GridManager, masqué au repos")
	overlay.set_shown(true)
	var shown := overlay.visible and overlay.is_shown()
	var hidden := not overlay.toggle_shown() and not overlay.visible and not overlay.is_shown()
	check(shown and hidden, "overlay debug : affichage puis bascule masquée")
	var mesh_inst := overlay.get_mesh_instance()
	var surface_mats_ok := mesh_inst != null and mesh_inst.mesh != null and mesh_inst.mesh.get_surface_count() == 2 and mesh_inst.mesh.surface_get_material(0) is StandardMaterial3D and mesh_inst.mesh.surface_get_material(1) is StandardMaterial3D
	check(surface_mats_ok and (mesh_inst.mesh.surface_get_material(1) as StandardMaterial3D).no_depth_test, "overlay debug : deux surfaces (remplissages + bordures) sans test de profondeur, par-dessus la scène")
	var base_plane := overlay.get_base_plane()
	var base_plane_mat := base_plane.material_override as ShaderMaterial if base_plane != null else null
	var base_plane_mesh := base_plane.mesh as PlaneMesh if base_plane != null else null
	check(base_plane != null and base_plane.visible and base_plane_mat != null and base_plane_mat.shader != null and base_plane_mat.shader.resource_path == "res://shaders/build_grid.gdshader" and base_plane_mesh != null and base_plane_mesh.size == Vector2(28.0, 8.0) and base_plane_mat.get_shader_parameter("cells") == Vector2(56.0, 16.0) and is_equal_approx(base_plane.position.x, -7.0) and is_equal_approx(base_plane.position.z, 0.0), "overlay debug : fond quadrillé shader build_grid aligné sur la grille 56×16 (28×8 m)")
	var default_grid := GridManager.new()
	var real_content := {"rooms": [
		{"id": "main_workshop", "pos": Vector2(0, 0), "exterior": false},
		{"id": "west", "pos": Vector2(-28, 0), "exterior": true},
		{"id": "north", "pos": Vector2(0, 24), "exterior": false},
		{"id": "east", "pos": Vector2(14, 24), "exterior": false},
	]}
	default_grid.configure_from_content(real_content, {})
	check(default_grid.origin == Vector2(-35, -4) and is_equal_approx(default_grid.cell_size, 1.0) and default_grid.cols == 56 and default_grid.rows == 32, "grille logique : GridConfig par défaut appliquée sans configuration explicite (origine -35, -4 ; 56×32)")
	check(default_grid.config_warnings.is_empty(), "grille logique : configuration par défaut sans avertissement")
	var shifted_cfg := GridConfig.new()
	shifted_cfg.grid_origin = Vector2(-34.95, -4)
	var shifted_grid := GridManager.new()
	shifted_grid.configure_from_content(real_content, {}, shifted_cfg)
	check(not shifted_grid.config_warnings.is_empty() and shifted_grid.origin == Vector2(-34.95, -4), "grille logique : origine décalée hors des pièces signalée par config_warnings (pas de troncature silencieuse)")
	var small_cfg := GridConfig.new()
	small_cfg.cell_size = 0.3
	var small_grid := GridManager.new()
	small_grid.configure_from_content(real_content, {}, small_cfg)
	check(not small_grid.config_warnings.is_empty(), "grille logique : cell_size 0,3 m ne divisant pas 14×8 m signalé par config_warnings")
	overlay.free()


# ───────────────────────────── 2. Obstacles scène, mur, rotations, chevauchement ─────────────────────────────

func _test_scene_obstacle_wall_and_rotations() -> void:
	print("[2] Détection automatique des murs, placement collé, 4 rotations, chevauchement")
	var scene_root := Node3D.new()
	scene_root.name = "GridTestScene"
	root.add_child(scene_root)
	var body := StaticBody3D.new()
	body.name = "AutoWall"
	body.collision_layer = GridManager.OBSTACLE_LAYER
	body.collision_mask = 0
	body.position = Vector3(0.5, 0.5, 8.0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.0, 16.0)
	cs.shape = box
	body.add_child(cs)
	scene_root.add_child(body)
	var ignore_body := StaticBody3D.new()
	ignore_body.name = "RoomPickLayer2"
	ignore_body.collision_layer = 2
	ignore_body.position = Vector3(4.5, 0.5, 4.0)
	var cs2 := CollisionShape3D.new()
	var box2 := BoxShape3D.new()
	box2.size = Vector3(2.0, 1.0, 2.0)
	cs2.shape = box2
	ignore_body.add_child(cs2)
	scene_root.add_child(ignore_body)
	var decor_mesh := MeshInstance3D.new()
	decor_mesh.name = "TaggedDecorMesh"
	var decor_box := BoxMesh.new()
	decor_box.size = Vector3(1.0, 1.0, 1.0)
	decor_mesh.mesh = decor_box
	decor_mesh.position = Vector3(12.0, 0.5, 4.0)
	decor_mesh.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	scene_root.add_child(decor_mesh)

	var grid := _fresh_grid(false)
	var obstacles := grid.rebuild_obstacles_from_scene(scene_root)
	check(obstacles == 1, "scan scène : 1 obstacle détecté (calque 8 uniquement, calque 2 ignoré)")
	check(grid.get_cell(Vector2i(12, 4)).state == GridManager.STATE_FREE, "scan scène : maillage décoratif sans collision ignoré (GridManager ne lit jamais les maillages)")
	var wall_cell := grid.get_cell(Vector2i(0, 2))
	check(wall_cell != null and wall_cell.state == GridManager.STATE_RESERVED and wall_cell.occupant_kind == GridManager.KIND_OBSTACLE and wall_cell.occupant_id == "obstacle:wall_0_AutoWall", "cellule du mur marquée réservée/obstacle automatiquement")
	check(grid.get_cell(Vector2i(1, 2)).state == GridManager.STATE_FREE, "cellule voisine du mur libre")
	var obs := grid.obstacle_at_coord(Vector2i(0, 2))
	check(not obs.is_empty() and str(obs.get("source", "")).contains("AutoWall"), "obstacle connaît son chemin source (%s)" % str(obs.get("source", "")))

	var pm := _new_manager(null, grid)
	var tiny := _make_data("tiny", 1, 1)
	var rect23 := _make_data("rect23", 2, 3)
	var anchored := Vector2i(1, 1)

	var r1 := pm.place_with_data(tiny, anchored, 0)
	check(_valid(r1) and grid.get_cell(Vector2i(1, 1)).occupant_id == str(r1.get("uid", "")), "plante 1×1 collée au mur (case 1,1 voisine de la case mur 0,1) : valide")
	check(grid.get_cell(Vector2i(0, 1)).occupant_kind == "obstacle" and grid.count_state(GridManager.STATE_OCCUPIED) == 1, "cellule du mur reste réservée, 1 cellule occupée")
	var tiny_uid := str(r1.get("uid", ""))
	var rec_tiny := grid.get_object(tiny_uid)
	check(rec_tiny.get("cells", Rect2i()) == Rect2i(1, 1, 1, 1) and int(rec_tiny.get("rotation", -1)) == 0, "enregistrement 1×1 : ancre, empreinte et rotation stockées dans GridManager")

	var r_wall := pm.place_with_data(tiny, Vector2i(0, 2), 0)
	check(not _valid(r_wall) and _codes_has(r_wall, "obstacle") and _reasons(r_wall).contains("mur"), "empiéter sur le mur (case 0,2) : refusé avec raison mur/obstacle")
	check(grid.count_state(GridManager.STATE_OCCUPIED) == 1 and grid.get_cell(Vector2i(0, 2)).occupant_kind == GridManager.KIND_OBSTACLE, "aucune occupation après refus, mur toujours réservé")

	var r0 := pm.place_with_data(rect23, Vector2i(2, 2), 0)
	check(_valid(r0), "bâtiment 2×3 rotation 0° placé")
	var uid0 := str(r0.get("uid", ""))
	check(grid.get_object(uid0).get("cells", Rect2i()) == Rect2i(2, 2, 2, 3), "2×3 à 0° occupe Rect2i(2, 2, 2, 3)")
	var all_cells_ok := true
	for z in range(2, 5):
		for x in range(2, 4):
			if grid.get_occupant(Vector2i(x, z)) != uid0:
				all_cells_ok = false
	check(all_cells_ok and grid.get_cell(Vector2i(4, 2)).state == GridManager.STATE_FREE, "les 6 cellules du 2×3 sont occupées, la case (4,2) reste libre")

	var r90 := pm.place_with_data(rect23, Vector2i(5, 1), 90)
	var r180 := pm.place_with_data(rect23, Vector2i(9, 2), 180)
	var r270 := pm.place_with_data(rect23, Vector2i(5, 5), 270)
	check(_valid(r90) and grid.get_object(str(r90.get("uid", ""))).get("cells", Rect2i()) == Rect2i(5, 1, 3, 2), "2×3 à 90° : empreinte 3×2 sur Rect2i(5, 1, 3, 2)")
	check(_valid(r180) and grid.get_object(str(r180.get("uid", ""))).get("cells", Rect2i()) == Rect2i(9, 2, 2, 3), "2×3 à 180° : empreinte 2×3 sur Rect2i(9, 2, 2, 3)")
	check(_valid(r270) and grid.get_object(str(r270.get("uid", ""))).get("cells", Rect2i()) == Rect2i(5, 5, 3, 2), "2×3 à 270° : empreinte 3×2 sur Rect2i(5, 5, 3, 2)")
	var rot_visual_ok := true
	for entry in [[r90, 90], [r180, 180], [r270, 270]]:
		var uid := str((entry[0] as Dictionary).get("uid", ""))
		var vis := _visual_for(pm, uid)
		if vis == null or posmod(int(round(vis.rotation_degrees.y)), 360) != int(entry[1]):
			rot_visual_ok = false
	check(rot_visual_ok, "visuels des 4 orientations alignés sur la rotation de la grille")
	check(grid.count_state(GridManager.STATE_OCCUPIED) == 1 + 6 + 6 + 6 + 6, "occupation cumulée : 25 cellules (1 + 4 × 6)")

	var wide := _make_data("wide32", 3, 2)
	var overlap_partial := pm.place_with_data(wide, Vector2i(8, 4), 0)
	check(not _valid(overlap_partial) and (_codes_has(overlap_partial, "occupancy") or _codes_has(overlap_partial, "overlap")), "chevauchement partiel (cases 9,4 et 10,4 déjà prises par le 2×3 à 180°) : refusé")
	check(_reasons(overlap_partial).contains("occupée") or _reasons(overlap_partial).contains("Chevauchement"), "raison du chevauchement partiel explicite")
	check(grid.count_state(GridManager.STATE_OCCUPIED) == 25 and grid.get_cell(Vector2i(8, 4)).state == GridManager.STATE_FREE, "aucune modification de la grille après chevauchement")
	var overlap_same := pm.place_with_data(tiny, Vector2i(2, 2), 0)
	check(not _valid(overlap_same) and grid.count_state(GridManager.STATE_OCCUPIED) == 25, "chevauchement total : refusé, grille inchangée")

	var report := pm.scan_scene()
	_print_scan_if_bad(report, "phase 2")
	check(bool(report.get("ok", false)) and int(report.get("error_count", 0)) == 0 and int(report.get("checked_objects", 0)) == 5, "scan de scène pur : 5 objets, 0 erreur")

	scene_root.queue_free()
	pm.queue_free()
	await process_frame


# ───────────────────────────── 3. Marge, distance, zones, rotation, fonds, aperçu, cycle ─────────────────────────────

func _test_validator_preview_move_remove_scan() -> void:
	print("[3] Règles de validation, marge, distance min, zones, fonds, aperçu, déplacement, retrait, scan")
	TycoonGame.save_path = TEST_SAVE
	var g := _new_game(101)
	g.money = 750.0
	var grid := _fresh_grid(true)
	var pm := _new_manager(g, grid)

	var tiny := _make_data("tiny", 1, 1)
	var dm := _make_data("margin_box", 1, 1, {"cost": 100.0, "margin": 1.0})
	var far := _make_data("far_box", 1, 1, {"min_distance": 1})
	var kiosk := _make_data("kiosk", 2, 1, {"zones": ["exterior"], "rotations": [0, 180]})
	var paid := _make_data("paid_box", 1, 1, {"cost": 300.0})
	var preview_data := _make_data("preview_box", 1, 2, {"cost": 200.0})
	var rich := _make_data("rich_box", 1, 1, {"cost": 5000.0})
	var faild := _make_data("fail_visual", 1, 1, {"cost": 100.0})
	var shelf := _make_data("shelf3", 2, 3)

	# Marge de sécurité.
	var rdm := pm.place_with_data(dm, Vector2i(2, 2), 0)
	check(_valid(rdm) and is_equal_approx(g.money, 650.0), "marge : bâtiment avec marge 1 m placé, débit de 100 € (750 → 650)")
	var dm_uid := str(rdm.get("uid", ""))
	check(grid.get_object(dm_uid).get("expanded_cells", Rect2i()) == Rect2i(1, 1, 3, 3), "marge : empreinte élargie stockée dans la grille")
	var r_margin_adj := pm.place_with_data(tiny, Vector2i(2, 3), 0)
	check(not _valid(r_margin_adj) and _codes_has(r_margin_adj, "overlap") and _reasons(r_margin_adj).contains("marge de sécurité"), "marge : case voisine (2,3) refusée pour chevauchement par la marge de sécurité")
	var r_margin_diag := pm.place_with_data(tiny, Vector2i(1, 3), 0)
	check(not _valid(r_margin_diag) and _reasons(r_margin_diag).contains("marge de sécurité"), "marge : diagonale (1,3) également refusée")
	check(grid.get_cell(Vector2i(2, 3)).state == GridManager.STATE_FREE, "marge : la case refusée reste libre")
	var r_tiny := pm.place_with_data(tiny, Vector2i(2, 4), 0)
	check(_valid(r_tiny) and is_equal_approx(g.money, 650.0), "marge : case à une case vide (2,4) valide, coût nul sans débit")
	var r_margin_wall := pm.place_with_data(dm, Vector2i(1, 6), 0)
	check(not _valid(r_margin_wall) and _codes_has(r_margin_wall, "obstacle"), "marge : empreinte élargie qui touche le mur (x=0) refusée")
	check(is_equal_approx(g.money, 650.0), "marge : aucun débit sur les placements refusés")

	# Distance minimale.
	var r_far1 := pm.place_with_data(far, Vector2i(8, 2), 0)
	check(_valid(r_far1), "distance min : premier bâtiment placé en (8,2)")
	var r_far_bad := pm.place_with_data(far, Vector2i(9, 2), 0)
	check(not _valid(r_far_bad) and _codes_has(r_far_bad, "min_distance") and _reasons(r_far_bad).contains("Distance minimale"), "distance min : voisin direct (9,2) refusé (écart 0 < 1)")
	var r_far_ok := pm.place_with_data(far, Vector2i(10, 2), 0)
	check(_valid(r_far_ok), "distance min : une case vide entre les deux (10,2) valide (écart 1)")

	# Zones, bornes et rotations.
	var r_kiosk_in := pm.place_with_data(kiosk, Vector2i(8, 6), 0)
	check(not _valid(r_kiosk_in) and _codes_has(r_kiosk_in, "zone") and _reasons(r_kiosk_in).contains("Zone incompatible"), "zone : kiosque extérieur refusé en zone intérieure")
	var r_kiosk_rot := pm.place_with_data(kiosk, Vector2i(4, 13), 90)
	check(not _valid(r_kiosk_rot) and _codes_has(r_kiosk_rot, "rotation") and _reasons(r_kiosk_rot).contains("Rotation 90°"), "rotation : kiosque à 90° refusé (rotations autorisées 0°/180°)")
	var r_kiosk_0 := pm.place_with_data(kiosk, Vector2i(4, 13), 0)
	var r_kiosk_180 := pm.place_with_data(kiosk, Vector2i(8, 13), 180)
	check(_valid(r_kiosk_0) and _valid(r_kiosk_180) and grid.get_object(str(r_kiosk_180.get("uid", ""))).get("cells", Rect2i()) == Rect2i(8, 13, 2, 1), "extérieur : kiosque 2×1 valide à 0° et 180° sur la parcelle")
	var r_locked := pm.place_with_data(tiny, Vector2i(20, 2), 0)
	check(not _valid(r_locked) and _codes_has(r_locked, "zone") and _reasons(r_locked).contains("verrouillée"), "zone : pièce verrouillée refusée (cellules réservées)")
	grid.set_zone_unlocked("locked_room", true)
	var r_unlocked := pm.place_with_data(tiny, Vector2i(20, 2), 0)
	check(_valid(r_unlocked) and grid.get_cell(Vector2i(20, 2)).occupant_id == str(r_unlocked.get("uid", "")), "zone : déverrouillage de la pièce libère les cellules, placement accepté")
	check(grid.get_occupant(Vector2i(20, 2)) == str(r_unlocked.get("uid", "")), "zone : occupant enregistré dans la case")

	var r_oob1 := pm.place_with_data(tiny, Vector2i(23, 12), 0)
	var r_oob2 := pm.place_with_data(tiny, Vector2i(25, 2), 0)
	var r_oob3 := pm.place_with_data(tiny, Vector2i(-2, 2), 0)
	check(not _valid(r_oob1) and not _valid(r_oob2) and not _valid(r_oob3) and _codes_has(r_oob1, "zone") and _codes_has(r_oob2, "zone") and _codes_has(r_oob3, "zone"), "limites : hors zone ou hors grille refusé (3 ancres testées)")
	check(_reasons(r_oob2).contains("zone constructible") or _reasons(r_oob3).contains("zone constructible"), "limites : raison « hors zone constructible » affichée")

	grid.set_cell_forbidden(Vector2i(14, 8), true)
	var r_forbid := pm.place_with_data(tiny, Vector2i(14, 8), 0)
	check(not _valid(r_forbid) and _codes_has(r_forbid, "zone") and _reasons(r_forbid).contains("interdite"), "règle propre de case : cellule interdite refusée")
	grid.set_cell_forbidden(Vector2i(14, 8), false)
	grid.set_cell_allowed_rotations(Vector2i(15, 9), [0])
	var r_cellrot_bad := pm.validate_placement(shelf, Vector2i(15, 9), 90)
	var r_cellrot_ok := pm.validate_placement(shelf, Vector2i(15, 9), 0)
	check(not _valid(r_cellrot_bad) and _codes_has(r_cellrot_bad, "rotation") and _reasons(r_cellrot_bad).contains("non autorisée sur la case"), "règle propre de case : rotation 90° refusée par la cellule (15,9)")
	check(_valid(r_cellrot_ok), "règle propre de case : rotation 0° acceptée par la cellule (15,9)")

	# Fonds : paiement seulement après validation, atomicité.
	var money_before := g.money
	var r_paid_invalid := pm.place_with_data(paid, Vector2i(2, 2), 0)
	check(not _valid(r_paid_invalid) and is_equal_approx(g.money, money_before), "fonds : placement invalide (case occupée) ne débite pas (650 € conservés)")
	var r_paid := pm.place_with_data(paid, Vector2i(14, 4), 0)
	check(_valid(r_paid) and is_equal_approx(g.money, 350.0), "fonds : placement valide débite 300 € après validation (650 → 350)")
	var paid_uid := str(r_paid.get("uid", ""))
	var r_rich := pm.place_with_data(rich, Vector2i(14, 6), 0)
	check(not _valid(r_rich) and _codes_has(r_rich, "funds") and _reasons(r_rich).contains("Fonds insuffisants") and is_equal_approx(g.money, 350.0), "fonds : bâtiment trop cher refusé, aucun débit")
	check(grid.get_cell(Vector2i(14, 6)).state == GridManager.STATE_FREE, "fonds : case visée par le refus reste libre")

	var records_before := g.placed_objects.size()
	var objs_before := grid.get_objects().size()
	var visuals_before := pm.objects_root.get_child_count()
	var r_fail := pm.place_with_data(faild, Vector2i(14, 8), 0)
	check(not _valid(r_fail) and _codes_has(r_fail, "instantiate"), "atomicité : échec d'instanciation refusé (code instantiate)")
	check(is_equal_approx(g.money, 350.0) and grid.get_cell(Vector2i(14, 8)).state == GridManager.STATE_FREE and grid.get_objects().size() == objs_before and g.placed_objects.size() == records_before and pm.objects_root.get_child_count() == visuals_before, "atomicité : ni débit, ni cellule occupée, ni visuel, ni sauvegarde après échec")

	# Aperçu : même validateur, vert/rouge, raison, confirmation revalidée.
	var preview_events: Array = []
	pm.preview_updated.connect(func(res: Dictionary): preview_events.append(res))
	check(pm.begin_place_data(preview_data, Vector2i(14, 7), 0), "aperçu : démarrage du mode placement (1×2)")
	check(pm.is_active() and pm.active_mode == "place" and pm.preview != null and pm.preview.is_active(), "aperçu : fantôme actif")
	check(pm.is_preview_valid() and pm.preview.is_showing_valid() and pm.preview.get_ghost_node() != null, "aperçu : fantôme présent et vert sur une case libre")
	check(pm.preview.get_ghost_color() == GridPlacementPreview.COLOR_VALID, "aperçu : couleur du fantôme = vert valide")
	check(pm.preview.get_tile_count() > 0, "aperçu : dalles d'empreinte affichées (%d)" % pm.preview.get_tile_count())
	var events_after_begin := preview_events.size()
	pm.set_preview_anchor(Vector2i(2, 2))
	check(not pm.is_preview_valid() and not pm.preview.is_showing_valid() and preview_events.size() > events_after_begin, "aperçu temps réel : déplacement sur case occupée → rouge et événement émis")
	check(pm.preview.get_ghost_color() == GridPlacementPreview.COLOR_INVALID, "aperçu : couleur du fantôme = rouge invalide")
	check(not pm.get_preview_result().get("reasons", []).is_empty() and _reasons(pm.get_preview_result()).contains("occupée"), "aperçu : raison du refus disponible (%s)" % _reasons(pm.get_preview_result()))
	var r_confirm_bad := pm.confirm_preview()
	check(not _valid(r_confirm_bad) and pm.is_active() and is_equal_approx(g.money, 350.0) and g.placed_objects.size() == records_before, "aperçu : confirmation invalide refusée, mode toujours actif, aucun débit")
	pm.set_preview_anchor(Vector2i(14, 7))
	check(pm.is_preview_valid() and pm.is_preview_valid(), "aperçu : retour sur case libre → valide")
	pm.rotate_preview()
	check(pm.get_preview_rotation() == 90 and pm.is_preview_valid(), "aperçu : rotation R → 90°, empreinte 2×1 valide")
	var r_confirm_ok := pm.confirm_preview()
	var preview_uid := str(r_confirm_ok.get("uid", ""))
	check(_valid(r_confirm_ok) and not pm.is_active() and not pm.preview.is_active() and not pm.preview.visible, "aperçu : confirmation valide crée l'objet et ferme le mode")
	check(is_equal_approx(g.money, 150.0) and grid.get_object(preview_uid).get("cells", Rect2i()) == Rect2i(14, 7, 2, 1) and int(grid.get_object(preview_uid).get("rotation", -1)) == 90, "aperçu : débit 200 € et empreinte 2×1 enregistrée à 90° (350 → 150)")

	# Déplacement : aperçu puis exécution atomique.
	check(pm.begin_move(preview_uid) and pm.active_mode == "move" and pm.is_preview_valid(), "déplacement : mode déplacement démarré sur l'objet, position actuelle valide")
	pm.set_preview_anchor(Vector2i(2, 2))
	check(not pm.is_preview_valid() and not pm.preview.is_showing_valid(), "déplacement : aperçu rouge sur case occupée")
	pm.cancel_active()
	check(not pm.is_active() and grid.has_object(preview_uid) and grid.get_cell(Vector2i(14, 7)).occupant_id == preview_uid, "déplacement : annulation conserve l'objet et ses cellules")
	var r_move_bad := pm.move_object(preview_uid, Vector2i(2, 2), 0)
	check(not _valid(r_move_bad) and grid.has_object(preview_uid) and grid.get_cell(Vector2i(14, 7)).occupant_id == preview_uid, "déplacement invalide refusé, objet et cellules inchangés")
	var vis_before_move := _visual_for(pm, preview_uid)
	var r_move := pm.move_object(preview_uid, Vector2i(14, 9), 0)
	check(_valid(r_move) and grid.get_object(preview_uid).get("cells", Rect2i()) == Rect2i(14, 9, 1, 2) and int(grid.get_object(preview_uid).get("rotation", -1)) == 0, "déplacement valide : nouvelle empreinte 1×2 à (14,9), rotation 0°")
	check(grid.get_cell(Vector2i(14, 7)).state == GridManager.STATE_FREE and grid.get_cell(Vector2i(15, 7)).state == GridManager.STATE_FREE, "déplacement : anciennes cellules libérées")
	check(grid.get_cell(Vector2i(14, 9)).occupant_id == preview_uid and grid.get_cell(Vector2i(14, 10)).occupant_id == preview_uid, "déplacement : nouvelles cellules occupées")
	check(vis_before_move != null and (not is_instance_valid(vis_before_move) or vis_before_move.is_queued_for_deletion()), "déplacement : ancien visuel retiré")
	var vis_after_move := _visual_for(pm, preview_uid)
	var expected_move_pos := grid.rect_to_world_center(Rect2i(14, 9, 1, 2))
	check(vis_after_move != null and vis_after_move.position.distance_to(expected_move_pos) < 0.01 and absf(wrapf(vis_after_move.rotation_degrees.y, -180.0, 180.0)) < 0.5, "déplacement : visuel recentré et réorienté sur la grille")
	check(not g.placed_objects.is_empty() and is_equal_approx(g.money, 150.0), "déplacement : aucun frais débité (150 € inchangés)")
	var game_rec_move := {}
	for raw in g.placed_objects:
		if str(raw.get("uid", "")) == preview_uid:
			game_rec_move = raw
	check(int(game_rec_move.get("cell_x", -1)) == 14 and int(game_rec_move.get("cell_z", -1)) == 9 and int(game_rec_move.get("rotation", -1)) == 0, "déplacement : sauvegarde placed_objects mise à jour")

	# Retrait et remboursement.
	check(grid.get_cell(Vector2i(14, 4)).occupant_id == paid_uid, "retrait : objet payant présent avant retrait")
	var r_remove := pm.remove_object(paid_uid)
	check(_valid(r_remove) and is_equal_approx(float(r_remove.get("refund", 0.0)), 150.0) and is_equal_approx(g.money, 300.0), "retrait : remboursement 50 % (150 €), solde 150 → 300 €")
	check(grid.get_cell(Vector2i(14, 4)).state == GridManager.STATE_FREE and grid.get_cell(Vector2i(14, 4)).occupant_id == "" and not grid.has_object(paid_uid), "retrait : cellule libérée et occupant retiré de la grille")
	var still_in_save := false
	for raw in g.placed_objects:
		if str(raw.get("uid", "")) == paid_uid:
			still_in_save = true
	check(not still_in_save and _visual_for(pm, paid_uid) == null, "retrait : entrée de sauvegarde et visuel supprimés")
	check(not _valid(pm.remove_object(paid_uid)), "retrait : second retrait du même objet refusé")

	# Scan du contenu valide.
	var report := pm.scan_scene()
	_print_scan_if_bad(report, "phase 3")
	check(bool(report.get("ok", false)) and int(report.get("error_count", 0)) == 0, "scan : 0 erreur sur les %d objets placés valides" % int(report.get("checked_objects", 0)))
	check(int(report.get("checked_objects", 0)) == grid.get_objects().size() and int(report.get("checked_cells", 0)) == grid.cells.size(), "scan : compteurs objets/cellules cohérents (%d objets, %d cellules)" % [int(report.get("checked_objects", 0)), int(report.get("checked_cells", 0))])

	# Scan : détection d'anomalies injectées volontairement.
	var orphan := Node3D.new()
	orphan.name = "OrphanTest"
	orphan.position = Vector3(3.0, 0.0, 3.0)
	pm.objects_root.add_child(orphan)
	var rep_orphan := pm.scan_scene()
	var e_orphan := _find_error(rep_orphan, "orphan_visual")
	check(not e_orphan.is_empty() and str(e_orphan.get("object", "")) == "OrphanTest" and str(e_orphan.get("path", "")).contains("OrphanTest") and (e_orphan.get("position", []) as Array).size() == 3, "scan : visuel orphelin signalé avec nom, chemin et position")
	pm.objects_root.remove_child(orphan)
	orphan.queue_free()

	var moved_visual := _visual_for(pm, preview_uid)
	var saved_visual_pos := moved_visual.position if moved_visual != null else Vector3.ZERO
	if moved_visual != null:
		moved_visual.position.x += 1.5
	var rep_unaligned := pm.scan_scene()
	var e_unaligned := _find_error(rep_unaligned, "unaligned_visual")
	check(not e_unaligned.is_empty() and str(e_unaligned.get("path", "")) != "" and (e_unaligned.get("position", []) as Array).size() == 3, "scan : objet non aligné signalé (chemin + position)")
	if moved_visual != null:
		moved_visual.position = saved_visual_pos

	var target_cell := grid.get_cell(Vector2i(14, 9))
	var saved_occ := target_cell.occupant_id
	target_cell.occupant_id = "intrus"
	var rep_cell := pm.scan_scene()
	check(_has_error_type(rep_cell, "cell_mismatch") or _has_error_type(rep_cell, "orphan_cell") or _has_error_type(rep_cell, "multiple_occupants"), "scan : incohérence d'occupation de cellule signalée")
	target_cell.occupant_id = saved_occ

	var saved_anchor = grid._objects[preview_uid].anchor
	grid._objects[preview_uid]["anchor"] = Vector2i(2, 2)
	var rep_overlap := pm.scan_scene()
	check(_has_error_type(rep_overlap, "overlap") and _has_error_type(rep_overlap, "footprint_mismatch"), "scan : chevauchement de deux objets et empreinte incohérente signalés")
	grid._objects[preview_uid]["anchor"] = saved_anchor
	var rep_clean := pm.scan_scene()
	_print_scan_if_bad(rep_clean, "après restaurations")
	check(bool(rep_clean.get("ok", false)), "scan : retour à 0 erreur après restauration des données")

	pm.queue_free()
	g.queue_free()
	await process_frame


# ───────────────────────────── 4. Sauvegarde / rechargement / migration v1 ─────────────────────────────

func _test_save_load_and_v1_migration() -> void:
	print("[4] Cycle sauvegarde → rechargement → grille identique, migration v1")
	TycoonGame.save_path = TEST_SAVE
	var g := _new_game(202)
	g.money = 2000.0
	var grid := _fresh_grid(true)
	var pm := _new_manager(g, grid)
	var plant_data := BuildingCatalog.by_id("deco_plant")
	var shelf_data := BuildingCatalog.by_id("display_shelf")
	var bench_data := BuildingCatalog.by_id("outdoor_kiosk")
	# Place 3 objets réels du catalogue : 1×1, 1×2 (non carré) et 2×1 extérieur.
	var a1 := _find_valid_anchor(pm, plant_data, 0, "main")
	var r1 := pm.place_with_data(plant_data, a1, 0)
	var a2 := _find_valid_anchor(pm, shelf_data, 90, "main")
	var r2 := pm.place_with_data(shelf_data, a2, 90)
	var a3 := _find_valid_anchor(pm, bench_data, 180, "yard")
	var r3 := pm.place_with_data(bench_data, a3, 180)
	check(_valid(r1) and _valid(r2) and _valid(r3), "3 objets placés (plante 1×1, présentoir 1×2 à 90°, kiosque extérieur à 180°)")
	var shelf_uid := str(r2.get("uid", ""))
	# Déplace le présentoir pour vérifier que la position déplacée est sauvegardée.
	var a2b := _find_valid_anchor(pm, shelf_data, 0, "main")
	if a2b != Vector2i(-999, -999):
		check(_valid(pm.move_object(shelf_uid, a2b, 0)), "présentoir déplacé avant sauvegarde")
	var snap_before := grid.snapshot()
	var money_before := g.money
	check(g.save_game(), "save_game() réussit")
	var raw_text := FileAccess.get_file_as_string(TycoonGame.save_path)
	var parsed = JSON.parse_string(raw_text)
	check(typeof(parsed) == TYPE_DICTIONARY and int((parsed as Dictionary).get("save_version", 0)) == TycoonGame.SAVE_VERSION, "sauvegarde au format version %d" % TycoonGame.SAVE_VERSION)
	check(typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).get("placed_objects", null) is Array and ((parsed as Dictionary).get("placed_objects", []) as Array).size() == 3, "champ additif placed_objects écrit (3 entrées)")

	var g2 := _new_game(203)
	check(g2.load_game(), "load_game() recharge la sauvegarde v3")
	check(is_equal_approx(g2.money, money_before) and g2.placed_objects.size() == 3, "solde et 3 objets placés rechargés")
	var fields_ok := true
	for raw in g2.placed_objects:
		for key in ["uid", "building_id", "cell_x", "cell_z", "rotation"]:
			if not raw.has(key):
				fields_ok = false
	check(fields_ok, "chaque entrée rechargée contient uid, building_id, cell_x, cell_z, rotation")

	var grid2 := _fresh_grid(true)
	var pm2 := _new_manager(g2, grid2)
	var restored := pm2.restore_from_game()
	check(restored == 3 and pm2.restore_issues.is_empty(), "restauration : 3 objets replacés dans la grille sans anomalie")
	var snap_after := grid2.snapshot()
	check(snap_after.get("objects", []) == snap_before.get("objects", []), "cycle : liste des objets identique (uid, type, ancre, rotation, empreinte, cellules)")
	check(snap_after.get("non_free_cells", []) == snap_before.get("non_free_cells", []), "cycle : état de toutes les cellules identique après rechargement")
	check(snap_after.get("obstacles", []) == snap_before.get("obstacles", []), "cycle : obstacles identiques après rechargement")
	check(bool(pm2.scan_scene().get("ok", false)) and pm2.objects_root.get_child_count() == 3, "cycle : scan 0 erreur et 3 visuels recréés")

	# Migration : vraie sauvegarde v1 d'origine (sans placed_objects, daily_* ni ops récents, avec express_*).
	var v1_data := {
		"godot_port": true, "save_version": 1, "saved_at": Time.get_unix_time_from_system(),
		"money": money_before, "reputation": 10.0, "level": 1, "xp": 0,
		"workshops_count": 1, "employees_count": 0, "clients_served": 0, "repairs_completed": 0,
		"shop_level_index": 0, "cash_desk_level": 0,
		"purchased_ids": [], "completed_trainings": [], "unlocked_rooms": ["main_workshop"],
		"room_items": {"main_workshop": ["workbench"]},
		"bench_levels": {"bench_1": 1}, "bench_staff": {"bench_1": ""}, "bench_jobs": {"bench_1": null}, "bench_completed": {"bench_1": null},
		"employees": [], "customers": [], "contracts_active": {}, "contracts_completed": [],
		"express_slots": [{"active": false}], "express_auto": false,
		"weather_mask": 0, "time_of_day": "day",
		"ops": {"satisfaction": 0.5, "reviews_received": 2, "review_history": [], "pending_warranty": 0, "warranty_timer": 0.0, "warranty_claims": 1, "successful_repairs": 2},
		"customer_counter": 0, "job_counter": 0,
	}
	check(not v1_data.has("placed_objects") and not v1_data.has("daily_last_day") and not v1_data.has("daily_streak") and v1_data.has("express_slots") and v1_data.has("express_auto"), "fixture v1 : format d'origine (sans placed_objects ni daily_*, avec express_*)")
	var v1_bytes := JSON.stringify(v1_data, "\t").to_utf8_buffer()
	var f := FileAccess.open(TEST_V1_SAVE, FileAccess.WRITE)
	f.store_buffer(v1_bytes)
	f.close()
	TycoonGame.save_path = TEST_V1_SAVE
	var g3 := _new_game(204)
	var loaded_v1 := g3.load_game()
	check(loaded_v1, "migration : sauvegarde v1 authentique chargeable")
	check(g3.unlocked_rooms.has("main_workshop") and g3.unlocked_rooms.has("reception"), "migration v1 → v3 : l'ancienne sauvegarde Atelier reçoit l'Accueil de base")
	check(g3.placed_objects.is_empty() and is_equal_approx(g3.money, money_before), "migration v1 → v3 : placed_objects vide par défaut, argent et progression conservés")
	check(g3._loaded_with_changes and int(g3.ops.reviews_received) == 2 and is_equal_approx(float(g3.ops.satisfaction), 0.5) and not g3.ops.has("warranty_claims"), "migration v1 → v3 : compteurs ops conservés, anciens champs ops ignorés")
	var grid_v1_copies := g3.get_migration_backups()
	check(grid_v1_copies.size() == 1 and str(grid_v1_copies[0]).get_file().begins_with("grid_placement_v1_test.json.migration-v1-") and FileAccess.get_file_as_bytes(str(grid_v1_copies[0])) == v1_bytes, "migration v1 → v3 : copie horodatée v1 exacte créée")
	var grid3 := _fresh_grid(true)
	var pm3 := _new_manager(g3, grid3)
	check(pm3.restore_from_game() == 0 and pm3.restore_issues.is_empty(), "migration : grille vide restaurée sans erreur depuis une sauvegarde v1")
	# Une sauvegarde corrompue (placed_objects mal typé) est refusée proprement.
	var bad_data: Dictionary = v1_data.duplicate(true)
	bad_data["save_version"] = 2
	bad_data["placed_objects"] = "invalide"
	var f_bad := FileAccess.open(TEST_V1_SAVE, FileAccess.WRITE)
	f_bad.store_string(JSON.stringify(bad_data, "\t"))
	f_bad.close()
	check(g3._read_save_file(TEST_V1_SAVE).is_empty(), "validation : placed_objects mal typé rejeté par _read_save_file")

	# Enregistrement non restauré : signalé au scan, déplacement refusé, retrait possible sans remboursement.
	g3.placed_objects.append({"uid": "orphan_restore_uid", "building_id": "deco_plant", "cell_x": 99, "cell_z": 99, "rotation": 0})
	check(pm3.restore_from_game() == 0 and pm3.restore_issues.size() == 1, "non restauré : entrée invalide signalée dans restore_issues")
	var rep_unrestored := pm3.scan_scene()
	check(not bool(rep_unrestored.get("ok", true)) and not _find_error(rep_unrestored, "unrestored_record").is_empty(), "non restauré : scan signale l'enregistrement non restauré")
	check(not pm3.begin_move("orphan_restore_uid"), "non restauré : déplacement refusé (aucun objet dans la grille)")
	var money_before_orphan := g3.money
	var r_orphan_remove := pm3.remove_object("orphan_restore_uid")
	check(_valid(r_orphan_remove) and bool(r_orphan_remove.get("unrestored", false)) and g3.placed_objects.is_empty() and is_equal_approx(g3.money, money_before_orphan), "non restauré : retrait supprime l'entrée de sauvegarde sans remboursement")
	check(bool(pm3.scan_scene().get("ok", false)), "non restauré : scan propre après retrait de l'enregistrement")
	TycoonGame.save_path = TEST_SAVE

	pm.queue_free()
	pm2.queue_free()
	pm3.queue_free()
	g.queue_free()
	g2.queue_free()
	g3.queue_free()
	await process_frame


func _test_camera_touch_and_manual_input(world: ShopWorld) -> void:
	print("[5b] Caméra : pan tactile, pincement et annulation du focus sur input manuel")
	var room_id := "storage"
	world.input_locked = false
	world.dragging = false
	world._clear_touch_state()
	_focus_camera_on_room(world, room_id)
	check(_camera_focus_visual(world, room_id, true), "caméra : focus de pièce actif avant les gestes (cadre de sélection visible)")
	var axes: Array = world._ground_axes()
	var fwd: Vector3 = axes[0]

	# Le toucher doit sélectionner la pièce une seule fois, uniquement au relâchement.
	var picks: Array[String] = []
	var collect := func(id: String): picks.append(id)
	world.room_clicked.connect(collect)
	var floor_pos: Vector2 = world.game.room_def(room_id).pos
	var tap_pos := world.cam.unproject_position(Vector3(floor_pos.x, 0.0, floor_pos.y))
	var simulated := InputEventMouseButton.new()
	simulated.device = InputEvent.DEVICE_ID_EMULATION
	simulated.button_index = MOUSE_BUTTON_LEFT
	simulated.pressed = true
	simulated.position = tap_pos
	world._unhandled_input(_make_touch_event(0, tap_pos, true))
	world._unhandled_input(simulated)
	check(picks.is_empty(), "toucher : ni l'appui ni la souris émulée ne sélectionnent de pièce")
	world._unhandled_input(_make_touch_event(0, tap_pos, false))
	check(picks == [room_id], "toucher : la pièce est sélectionnée une seule fois au relâchement")
	picks.clear()
	world._unhandled_input(_make_touch_event(0, tap_pos, true))
	var offset := Vector2(40, 0)
	world._unhandled_input(_make_drag_event(0, tap_pos + offset, offset))
	world._unhandled_input(_make_drag_event(0, tap_pos, -offset))
	world._unhandled_input(_make_touch_event(0, tap_pos, false))
	var canceled := _make_touch_event(0, tap_pos, false)
	canceled.canceled = true
	world._unhandled_input(_make_touch_event(0, tap_pos, true))
	world._unhandled_input(canceled)
	check(picks.is_empty(), "toucher : glissement aller-retour et geste annulé ne sélectionnent rien")
	_focus_camera_on_room(world, room_id)
	# Un appui seul ne déplace rien et n'annule pas le focus.
	var before_tap: Vector3 = world.cam_focus_target
	world._unhandled_input(_make_touch_event(0, Vector2(300, 500), true))
	check(world._touches.size() == 1 and world.cam_focus_target.distance_to(before_tap) < 0.0001 and _camera_focus_visual(world, room_id, true), "caméra tactile : appui à un doigt sans glissement — vue et focus inchangés")
	world._unhandled_input(_make_touch_event(0, Vector2(300, 500), false))
	check(world._touches.is_empty() and _camera_focus_visual(world, room_id, true), "caméra tactile : relâcher le doigt vide l'état tactile sans casser le focus")

	picks.clear()
	# Pan à un doigt : la scène suit le doigt et le focus manuel est abandonné.
	_focus_camera_on_room(world, room_id)
	var pan_start: Vector3 = world.cam_focus_target
	var pan_start_zoom: float = world.cam_zoom_target
	var pan_delta := Vector2(45.0, -30.0)
	world._unhandled_input(_make_touch_event(0, Vector2(300, 500), true))
	world._unhandled_input(_make_drag_event(0, Vector2(300, 500) + pan_delta, pan_delta))
	check((world.cam.unproject_position(pan_start) - world.cam.unproject_position(world.cam_focus_target)).distance_to(pan_delta) < 0.1 and is_equal_approx(world.cam_zoom_target, pan_start_zoom), "caméra tactile : glisser à un doigt déplace la cible dans le plan du sol (%.2f m), zoom inchangé" % world.cam_focus_target.distance_to(pan_start))
	check(_camera_focus_visual(world, room_id, false), "caméra tactile : le pan à un doigt annule le focus de pièce (cadre de sélection masqué)")
	world._unhandled_input(_make_touch_event(0, Vector2(300, 500) + pan_delta, false))
	check(world._touches.is_empty(), "caméra tactile : fin du pan à un doigt — état tactile vide")

	# Pincement à deux doigts : zoom par rapport d'écartement + pan par le milieu.
	_focus_camera_on_room(world, room_id)
	var pinch_start_target: Vector3 = world.cam_focus_target
	var pinch_start_zoom: float = world.cam_zoom_target
	var mid_delta := Vector2(-10.0, -20.0)
	var pinch_expected_zoom := clampf(pinch_start_zoom * (120.0 / 180.0), ShopWorld.CAM_ZOOM_MIN, ShopWorld.CAM_ZOOM_MAX)
	world._unhandled_input(_make_touch_event(0, Vector2(300, 600), true))
	world._unhandled_input(_make_touch_event(1, Vector2(420, 600), true))
	check(world._touches.size() == 2 and is_equal_approx(world._touch_spread, 120.0), "caméra tactile : deux doigts posés préparent le pincement (écart 120 px)")
	world._unhandled_input(_make_drag_event(0, Vector2(260, 580), Vector2(-40, -20)))
	world._unhandled_input(_make_drag_event(1, Vector2(440, 580), Vector2(20, -20)))
	check(absf(world.cam_zoom_target - pinch_expected_zoom) < 0.002 and world.cam_zoom_target < pinch_start_zoom, "caméra tactile : pincement à deux doigts — zoom selon le rapport d'écartement (%.3f → %.3f)" % [pinch_start_zoom, world.cam_zoom_target])
	check((world.cam.unproject_position(pinch_start_target) - world.cam.unproject_position(world.cam_focus_target)).distance_to(mid_delta) < 0.1, "caméra tactile : déplacement du milieu des doigts pendant le pincement (%.2f m)" % world.cam_focus_target.distance_to(pinch_start_target))
	check(_camera_focus_visual(world, room_id, false), "caméra tactile : le pincement annule le focus de pièce (cadre de sélection masqué)")
	world._unhandled_input(_make_touch_event(0, Vector2(260, 580), false))
	world._unhandled_input(_make_touch_event(1, Vector2(440, 580), false))
	check(world._touches.is_empty() and is_zero_approx(world._touch_spread), "caméra tactile : lever les deux doigts réinitialise l'état tactile")

	check(picks.is_empty(), "toucher : ni le déplacement ni le pincement n'ouvrent de pièce")
	world.room_clicked.disconnect(collect)
	# Molette : zoom manuel et abandon du focus.
	_focus_camera_on_room(world, room_id)
	var wheel_zoom_up: float = world.cam_zoom_target
	var wheel_up := InputEventMouseButton.new()
	wheel_up.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_up.pressed = true
	wheel_up.position = Vector2(360, 640)
	world._unhandled_input(wheel_up)
	check(is_equal_approx(world.cam_zoom_target, clampf(wheel_zoom_up - 0.08, ShopWorld.CAM_ZOOM_MIN, ShopWorld.CAM_ZOOM_MAX)) and _camera_focus_visual(world, room_id, false), "caméra : molette avant — zoom et annulation du focus manuel")
	world.focus_room(room_id)
	var wheel_zoom_down: float = world.cam_zoom_target
	var wheel_down := InputEventMouseButton.new()
	wheel_down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_down.pressed = true
	wheel_down.position = Vector2(360, 640)
	world._unhandled_input(wheel_down)
	check(is_equal_approx(world.cam_zoom_target, clampf(wheel_zoom_down + 0.08, ShopWorld.CAM_ZOOM_MIN, ShopWorld.CAM_ZOOM_MAX)) and _camera_focus_visual(world, room_id, false), "caméra : molette arrière — zoom et annulation du focus manuel")
	world.focus_room(room_id)
	check(_camera_focus_visual(world, room_id, true), "caméra : redemander une pièce réactive le focus après annulation")

	# Clic droit maintenu : pan souris et abandon du focus.
	_focus_camera_on_room(world, room_id)
	var drag_start: Vector3 = world.cam_focus_target
	var drag_delta := Vector2(50.0, 20.0)
	var right_press := InputEventMouseButton.new()
	right_press.button_index = MOUSE_BUTTON_RIGHT
	right_press.pressed = true
	right_press.position = Vector2(400, 500)
	world._unhandled_input(right_press)
	var right_motion := InputEventMouseMotion.new()
	right_motion.position = Vector2(450, 520)
	right_motion.relative = drag_delta
	world._unhandled_input(right_motion)
	check(world.dragging and (world.cam.unproject_position(drag_start) - world.cam.unproject_position(world.cam_focus_target)).distance_to(drag_delta) < 0.1 and _camera_focus_visual(world, room_id, false), "caméra : glisser avec le clic droit déplace la vue et annule le focus manuel (%.2f m)" % world.cam_focus_target.distance_to(drag_start))
	var right_release := InputEventMouseButton.new()
	right_release.button_index = MOUSE_BUTTON_RIGHT
	right_release.pressed = false
	right_release.position = Vector2(450, 520)
	world._unhandled_input(right_release)
	check(not world.dragging, "caméra : relâcher le clic droit termine le glissement")

	# Pan clavier (W) : _process_camera déplace la cible et abandonne le focus.
	_focus_camera_on_room(world, room_id)
	var key_start: Vector3 = world.cam_focus_target
	var key_zoom: float = world.cam_zoom
	var key_press := InputEventKey.new()
	key_press.keycode = KEY_W
	key_press.physical_keycode = KEY_W
	key_press.pressed = true
	Input.parse_input_event(key_press)
	Input.flush_buffered_events()
	var key_state := Input.is_physical_key_pressed(KEY_W)
	world._process_camera(0.25)
	var key_release := InputEventKey.new()
	key_release.keycode = KEY_W
	key_release.physical_keycode = KEY_W
	key_release.pressed = false
	Input.parse_input_event(key_release)
	Input.flush_buffered_events()
	var key_expected: Vector3 = world._clamp_cam_xz(key_start + fwd * 14.0 * key_zoom * 0.25)
	check(key_state and world.cam_focus_target.distance_to(key_expected) < 0.01 and _camera_focus_visual(world, room_id, false), "caméra : pan clavier (W) — déplacement dans _process_camera et annulation du focus manuel (%.2f m)" % world.cam_focus_target.distance_to(key_start))

	# Entrées verrouillées (panneau, modale) : aucun geste ni zoom ne s'applique, le focus reste.
	_focus_camera_on_room(world, room_id)
	var locked_target: Vector3 = world.cam_focus_target
	var locked_zoom: float = world.cam_zoom_target
	world.input_locked = true
	world._unhandled_input(_make_touch_event(0, Vector2(300, 500), true))
	world._unhandled_input(_make_drag_event(0, Vector2(340, 500), Vector2(40, 0)))
	var locked_wheel := InputEventMouseButton.new()
	locked_wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	locked_wheel.pressed = true
	locked_wheel.position = Vector2(360, 640)
	world._unhandled_input(locked_wheel)
	check(world.cam_focus_target.distance_to(locked_target) < 0.0001 and is_equal_approx(world.cam_zoom_target, locked_zoom) and world._touches.is_empty() and _camera_focus_visual(world, room_id, true), "caméra : entrées verrouillées ignorées — vue et focus inchangés")
	world.input_locked = false
	world.dragging = false
	world._clear_touch_state()
	world.reset_camera()
	_sync_camera_pose(world)


# ───────────────────────────── 5. Monde réel + sauvegarde (grille interne, sans UI joueur) ─────────────────────────────

func _test_real_world_and_hud() -> void:
	print("[5] Monde réel : grille 56×32, obstacles auto, scan existant, équipements prédéfinis, sauvegarde")
	TycoonGame.save_path = TEST_WORLD_SAVE
	_cleanup_test_saves()
	var g := _new_game(505)
	g.money = 5000.0
	var world := ShopWorld.new()
	world.name = "GridWorld"
	root.add_child(world)
	world.setup(g)
	var hud := GameHUD.new()
	hud.name = "GridHUD"
	root.add_child(hud)
	hud.setup(g, world)
	# Le serveur headless ouvre une fenêtre carrée : on force le rapport 9:16 pour tester le format vertical.
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await process_frame
	var vp_size: Vector2 = root.get_visible_rect().size
	check(int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)) == 720 and int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)) == 1280 and int(ProjectSettings.get_setting("display/window/handheld/orientation", 0)) == 1 and not bool(ProjectSettings.get_setting("display/window/size/resizable", true)) and vp_size.y > vp_size.x, "format vertical : viewport de base 720×1280, orientation portrait et fenêtre desktop non redimensionnable (%s)" % str(vp_size))
	check(world._is_portrait_layout() and is_equal_approx(world._camera_fit(), ShopWorld.PORTRAIT_CAMERA_FIT), "caméra portrait : cadrage élargi actif (×%.2f)" % world._camera_fit())
	check(hud.toast_box != null and hud.toast_box.get_index() > hud.menu_panel.get_index() and hud.toast_box.get_index() > hud.room_panel.get_index() and hud.toast_box.get_index() > hud.daily_popup.get_index() and hud.toast_box.get_index() > hud.offline_popup.get_index() and hud.toast_box.get_index() > hud.save_warning_popup.get_index(), "HUD vertical : toasts au-dessus des menus, panneaux et modales")
	hud._on_toast("Test notification au-dessus", "info")
	await process_frame
	var toast_last := hud.toast_box.get_child(hud.toast_box.get_child_count() - 1) as Control if hud.toast_box.get_child_count() > 0 else null
	check(hud.toast_box.z_index > 0 and toast_last != null and toast_last.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.toast_box.mouse_filter == Control.MOUSE_FILTER_IGNORE, "HUD vertical : toast visible au-dessus et transparent aux clics")
	for toast_i in 5:
		hud._on_toast("Notification %d" % toast_i, "info")
	await process_frame
	await process_frame
	var toast_rect := hud.toast_box.get_global_rect()
	check(hud.toast_box.get_child_count() > 0 and hud.toast_box.get_child_count() <= 3, "HUD vertical : pile de notifications limitée à 3 (%d)" % hud.toast_box.get_child_count())
	check(hud.toast_box.position.y >= 80.0 and hud.toast_box.position.y < 180.0 and toast_rect.position.x >= 0.0 and toast_rect.end.x <= vp_size.x + 0.5 and absf(toast_rect.get_center().x - vp_size.x * 0.5) <= 2.0 and toast_rect.size.x >= 260.0 and toast_rect.size.x <= GameHUD.TOAST_MAX_WIDTH + 0.5, "HUD vertical : notifications centrées en haut sous la barre supérieure (%s)" % str(toast_rect))

	check(world.grid_manager != null and world.placement_manager != null, "monde : GridManager et PlacementManager créés par ShopWorld.setup")
	var grid := world.grid_manager
	var pm := world.placement_manager
	check(grid.cols == 56 and grid.rows == 32 and is_equal_approx(grid.cell_size, 1.0) and grid.cells.size() == 1792, "grille réelle : 56×32 cases de 1 m (1792 cellules)")
	check(grid.origin == Vector2(-35, -4), "grille réelle : origine monde (-35, -4) alignée sur le complexe")
	check(world.grid_config != null and world.grid_config.resource_path == "res://data/grid/grid_config.tres" and is_equal_approx(grid.cell_size, world.grid_config.cell_size) and grid.origin == world.grid_config.sanitized_origin(), "grille réelle : cell_size et grid_origin lus depuis GridConfig, sans lecture du carrelage")
	var overlay_node := world.grid_debug_overlay
	var overlay_snap: Dictionary = overlay_node.get_config_snapshot() if overlay_node != null else {}
	var lazy_mesh: MeshInstance3D = overlay_node.get_mesh_instance() if overlay_node != null else null
	check(overlay_node != null and not overlay_node.visible and lazy_mesh == null and int(overlay_snap.get("cells", 0)) == 0, "overlay debug : reconstruction paresseuse au repos (masqué, aucun maillage construit)")
	var dbg_row := {}
	for r in g.get_menu_rows("system"):
		if typeof(r) == TYPE_DICTIONARY and str((r as Dictionary).get("key", "")) == "system_grid_debug":
			dbg_row = r
	check(dbg_row.is_empty(), "HUD : aucune option Grille logique dans le menu SYSTÈME (debug réservé à F9)")
	check(g.request_grid_debug_toggle() and g.grid_debug_visible and world.grid_debug_overlay.visible, "overlay debug : activation par F9 (signal grid_debug_toggled)")
	overlay_snap = world.grid_debug_overlay.get_config_snapshot()
	var shown_mesh: MeshInstance3D = world.grid_debug_overlay.get_mesh_instance()
	check(
		shown_mesh != null and shown_mesh.mesh != null
		and int(overlay_snap.get("cells", 0)) == 1792 and Rect2(overlay_snap.get("bounds", Rect2())) == Rect2(-35, -4, 56, 32)
		and int(overlay_snap.get("line_segments", 0)) > 0 and int(overlay_snap.get("obstacle_cells", 0)) > 0,
		"overlay debug : grille logique 56×32 et obstacles reconstruits depuis la config à l'affichage"
	)
	var grid_base := world.grid_debug_overlay.get_base_plane()
	var grid_base_mat := grid_base.material_override as ShaderMaterial if grid_base != null else null
	var grid_base_mesh := grid_base.mesh as PlaneMesh if grid_base != null else null
	check(grid_base != null and grid_base.visible and grid_base_mat != null and grid_base_mat.shader != null and grid_base_mat.shader.resource_path == "res://shaders/build_grid.gdshader" and grid_base_mat.get_shader_parameter("cells") == Vector2(56.0, 32.0) and grid_base_mesh != null and grid_base_mesh.size == Vector2(56.0, 32.0) and is_equal_approx(grid_base.position.x, -7.0) and is_equal_approx(grid_base.position.z, 12.0), "overlay debug : fond quadrillé shader build_grid 56×32 aligné sur la grille réelle")
	var ev_f9 := InputEventKey.new()
	ev_f9.keycode = KEY_F9
	ev_f9.pressed = true
	world._unhandled_input(ev_f9)
	check(not g.grid_debug_visible and not world.grid_debug_overlay.visible, "overlay debug : touche F9 masque l'overlay")
	world._unhandled_input(ev_f9)
	check(g.grid_debug_visible and world.grid_debug_overlay.visible, "overlay debug : touche F9 affiche l'overlay depuis l'état masqué")
	g.set_grid_debug_visible(false)
	var base_cell := grid.get_cell(grid.world_to_cell(Vector3(0, 0, 0)))
	check(base_cell != null and base_cell.zone_id == "reception" and base_cell.zone_type == "interior" and bool(base_cell.rules.get("unlocked", false)), "zone Accueil de base reconnue (intérieur déverrouillé)")
	var atelier_locked_cell := grid.get_cell(grid.world_to_cell(Vector3(14, 0, 0)))
	check(atelier_locked_cell != null and atelier_locked_cell.zone_id == "main_workshop" and atelier_locked_cell.zone_type == "interior" and atelier_locked_cell.state == GridManager.STATE_RESERVED and atelier_locked_cell.occupant_kind == GridManager.KIND_LOCKED, "zone Atelier à (14,0) verrouillée au départ (cellules réservées)")
	var service_ids: Array = []
	var bench1_anchor_zone := ""
	for anchor in grid.get_service_anchors():
		service_ids.append(str(anchor.get("id", "")))
		if str(anchor.get("id", "")) == "workbench_bench_1":
			bench1_anchor_zone = str(anchor.get("zone_id", ""))
	var base_entry := grid.get_zone_entry_cell("reception")
	check(service_ids.has("entry_reception") and not service_ids.has("entry_main_workshop") and service_ids.has("counter") and bench1_anchor_zone == "reception" and base_entry.x >= 0 and grid.get_zone_entry_anchor("reception").get("cells", []).has(base_entry), "monde réel : ancrages de connectivité enregistrés (entrée Accueil, comptoir, établi 1 hybride dans l'Accueil) %s entrée=%s" % [str(service_ids), str(base_entry)])
	var door_grid_cell := grid.world_to_cell(Vector3(GameContent.DOOR_INSIDE.x, 0.0, GameContent.DOOR_INSIDE.z))
	var door_grid_obj := grid.get_cell(door_grid_cell)
	check(base_entry == door_grid_cell and door_grid_obj != null and door_grid_obj.state == GridManager.STATE_FREE and door_grid_obj.occupant_kind == "", "monde réel : entrée de l'Accueil sur la vraie case de porte, ouverte dans la façade (%s)" % str(base_entry))
	check(service_ids.has("workbench_bench_2") == false, "monde réel : établis non construits exclus des ancrages de connectivité")
	var cash_data := BuildingCatalog.by_id("cash_register")
	var cash_near := _find_valid_anchor(pm, cash_data, 0, "reception")
	check(cash_data != null and cash_near.x >= 0 and _valid(pm.validate_placement(cash_data, cash_near, 0)), "monde réel : caisse valide dans la zone Accueil et près de l'entrée (%s)" % str(cash_near))
	var cash_far_only_distance := false
	if cash_data != null:
		for z in grid.rows:
			for x in grid.cols:
				var cc := grid.get_cell(Vector2i(x, z))
				if cc == null or cc.zone_id != "reception":
					continue
				var cres := pm.validate_placement(cash_data, Vector2i(x, z), 0)
				var ccodes: Array = cres.get("codes", [])
				if ccodes.size() == 1 and str(ccodes[0]) == "entry_distance" and _reasons(cres).contains("Trop loin de l'entrée"):
					cash_far_only_distance = true
					break
			if cash_far_only_distance:
				break
	check(cash_far_only_distance, "monde réel : caisse refusée uniquement pour éloignement de l'entrée (contrainte BuildingData)")
	var storage_cell := grid.get_cell(grid.world_to_cell(Vector3(0, 0, 8)))
	check(storage_cell != null and storage_cell.zone_id == "storage" and storage_cell.state == GridManager.STATE_RESERVED and storage_cell.occupant_kind == GridManager.KIND_LOCKED, "pièce verrouillée (stockage) : cellules réservées")
	var ring_cell := grid.get_cell(grid.world_to_cell(Vector3(-6.5, 0, 0)))
	check(ring_cell != null and ring_cell.state == GridManager.STATE_RESERVED and ring_cell.occupant_kind == GridManager.KIND_OBSTACLE, "mur périphérique : cellules réservées comme obstacles depuis la scène")
	var counter_cell := grid.get_cell(grid.world_to_cell(Vector3(0, 0, -2.5)))
	check(counter_cell != null and counter_cell.occupant_kind == GridManager.KIND_OBSTACLE, "comptoir fixe de l'Accueil : volume réservé détecté")
	check(grid.get_obstacles().size() >= 50, "obstacles détectés automatiquement : %d (murs, comptoir, établis legacy, décor fixe)" % grid.get_obstacles().size())
	var group_obstacle_count := 0
	var group_obstacle_cell := Vector2i(-1, -1)
	for oid in grid.get_obstacles().keys():
		if not str(oid).begins_with("group_"):
			continue
		group_obstacle_count += 1
		var orect: Rect2i = grid.get_obstacles()[oid].cells
		if group_obstacle_cell.x < 0:
			for coord in grid.iter_coords(orect):
				var gc := grid.get_cell(coord)
				if gc != null and gc.zone_id == "reception" and bool(gc.rules.get("unlocked", false)):
					group_obstacle_cell = coord
					break
	check(group_obstacle_count > 0, "obstacles du décor grid_obstacles convertis en collisions lues par GridManager (%d)" % group_obstacle_count)
	var proxy_group_bodies := 0
	if world.grid_obstacle_root != null:
		for ch in world.grid_obstacle_root.get_children():
			if ch is StaticBody3D:
				var sb := ch as StaticBody3D
				if (int(sb.collision_layer) & GridManager.OBSTACLE_LAYER) != 0 and str(sb.get_meta("grid_obstacle_id", "")).begins_with("group_"):
					proxy_group_bodies += 1
	check(proxy_group_bodies == group_obstacle_count and proxy_group_bodies > 0, "décor grid_obstacles converti en volumes StaticBody3D couche 8 lus par GridManager (%d)" % proxy_group_bodies)
	var r_group := pm.validate_placement(BuildingCatalog.by_id("deco_plant"), group_obstacle_cell, 0)
	check(group_obstacle_cell.x >= 0 and not _valid(r_group) and _codes_has(r_group, "obstacle"), "placement refusé sur un décor fixe taggé grid_obstacles (%s)" % str(group_obstacle_cell))
	check(grid.count_state(GridManager.STATE_FREE) > 100, "cellules libres dans le complexe : %d" % grid.count_state(GridManager.STATE_FREE))
	var anchor_plant := _find_valid_anchor(pm, BuildingCatalog.by_id("deco_plant"), 0, "reception")
	check(anchor_plant.x >= 0, "au moins une case libre valide pour la plante dans l'Accueil de base (%s)" % str(anchor_plant))
	var anchor_shelf := _find_valid_anchor(pm, BuildingCatalog.by_id("display_shelf"), 0, "reception")
	check(anchor_shelf.x >= 0, "au moins une case libre valide pour le présentoir 1×2 dans l'Accueil (%s)" % str(anchor_shelf))
	var anchor_bench := _find_valid_anchor(pm, BuildingCatalog.by_id("waiting_bench"), 0, "reception")
	check(anchor_bench.x >= 0, "au moins une case libre valide pour le banc 2×1 dans l'Accueil (%s)" % str(anchor_bench))

	var report0 := world.scan_grid()
	_print_scan_if_bad(report0, "contenu existant")
	check(bool(report0.get("ok", false)) and int(report0.get("error_count", 0)) == 0 and int(report0.get("checked_objects", 0)) == 0, "scan complet du contenu existant : 0 erreur (aucun objet placé, 1792 cellules)")
	check(pm.restore_issues.is_empty(), "aucun objet fixe existant n'est entré dans la grille comme objet plaçable")

	# UI : aucune grille côté joueur ; les équipements passent par le panneau de pièce.
	check(not hud.tab_buttons.has("placement") and not hud.tab_buttons.has("employees") and GameHUD.TABS.size() == 5, "HUD : aucun onglet PLACER ni EMPLOYÉS (5 onglets, pas de grille joueur)")
	check(hud.get("dock_buttons") == null and hud.find_child("BottomDock", true, false) == null and not hud.tab_buttons.has("place") and not hud.tab_buttons.has("grid") and hud.xp_ring != null and hud.level_page != null and hud.money_panel != null and hud.gauge_panel != null and hud.level_panel != null and hud.clock_panel != null and hud.money_panel.visible and hud.top_bar.visible, "HUD : barre supérieure (rond d'expérience + 3 colonnes) et barre basse, sans dock de placement ni tuile PLACER/GRILLE")
	var grid_nav_rect := hud.bottom_nav.get_global_rect()
	check(hud.bottom_nav != null and hud.bottom_nav.visible and hud.nav_buttons.size() == 2 and grid_nav_rect.position.x >= 0.0 and grid_nav_rect.end.x <= vp_size.x + 0.5 and grid_nav_rect.position.y >= vp_size.y - 120.0 and grid_nav_rect.end.y <= vp_size.y + 0.5 and grid_nav_rect.size.x >= vp_size.x - 30.0, "HUD vertical : barre de navigation basse à 2 boutons, collée en bas (%s)" % str(grid_nav_rect))
	check(hud.find_child("PlacementBar", true, false) == null and g.get_menu_rows("placement").is_empty(), "HUD : aucune barre de placement ni catalogue grille côté joueur")
	var grid_tab_before := hud.active_tab
	hud._switch_tab("placement")
	check(hud.active_tab == grid_tab_before and hud.active_tab != "placement", "HUD : onglet placement refusé, onglet courant inchangé")
	hud._set_menu_open(true)
	await process_frame
	check(hud.menu_open and hud.active_tab == "shop", "HUD : menu ouvert sur l'onglet boutique")
	var menu_rect := hud.menu_panel.get_global_rect()
	check(menu_rect.position.x >= 0.0 and menu_rect.end.x <= vp_size.x + 0.5 and menu_rect.position.y >= 0.0 and menu_rect.end.y <= vp_size.y + 0.5 and menu_rect.size.x >= vp_size.x * 0.9, "HUD vertical : menu pleine largeur contenu dans l'écran (%s)" % str(menu_rect))
	hud._set_menu_open(false)
	await process_frame
	hud._open_settings_panel()
	await process_frame
	var settings_rect := hud.settings_panel.get_global_rect()
	check(hud.settings_open and settings_rect.position.x >= 0.0 and settings_rect.end.x <= vp_size.x + 0.5 and settings_rect.position.y >= 0.0 and settings_rect.end.y <= vp_size.y + 0.5 and settings_rect.size.x >= vp_size.x * 0.9 and settings_rect.size.y < vp_size.y * 0.6, "HUD vertical : panneau Paramètres compact contenu dans l'écran (%s)" % str(settings_rect))
	hud._close_settings_panel()
	await process_frame
	# Rond d'expérience en haut à gauche + page de niveau compacte.
	var ring_rect := hud.xp_ring.get_global_rect()
	var money_rect := hud.money_panel.get_global_rect()
	var right_rect := hud.clock_panel.get_global_rect()
	check(hud.xp_ring.visible and ring_rect.position.x >= 0.0 and ring_rect.position.x < money_rect.position.x and ring_rect.end.x <= money_rect.position.x + 0.5 and ring_rect.position.y >= 0.0 and ring_rect.end.y <= 100.0 and is_equal_approx(ring_rect.size.x, ring_rect.size.y) and ring_rect.size.x >= 48.0, "HUD vertical : rond d'expérience carré en haut à gauche, avant le panneau argent (%s)" % str(ring_rect))
	check(right_rect.end.x <= vp_size.x + 0.5 and hud.money_label.get_global_rect().end.x <= money_rect.end.x + 0.5 and hud.level_label.get_global_rect().end.x <= hud.level_panel.get_global_rect().end.x + 0.5 and hud.clock_label.get_global_rect().end.x <= right_rect.end.x + 0.5, "HUD vertical : barre supérieure avec rond XP sans débordement des compteurs")
	g.level = 3
	g.xp = TycoonGame.XP_PER_LEVEL * 2 + 40
	hud._refresh_top_bar()
	hud._open_level_page()
	await process_frame
	var level_rect := hud.level_page.get_global_rect()
	check(hud.level_page_open and level_rect.position.x >= 0.0 and level_rect.end.x <= vp_size.x + 0.5 and level_rect.position.y >= 0.0 and level_rect.end.y <= vp_size.y + 0.5 and level_rect.size.x >= vp_size.x * 0.9 and level_rect.size.y < vp_size.y * 0.4, "HUD vertical : page de niveau compacte contenue dans l'écran (%s)" % str(level_rect))
	hud._close_level_page()
	g.level = 1
	g.xp = 0
	hud._refresh_top_bar()
	await process_frame
	# Panneau de pièce en portrait : feuille basse, la pièce est remontée au-dessus du panneau.
	hud.open_room("reception")
	for f in 3:
		await process_frame
	var main_room := g.room_def("reception")
	var panel_h := maxf(0.0, -hud.room_panel.offset_top)
	check(hud.room_panel.visible and is_zero_approx(world._panel_inset) and world._panel_bottom_inset > 0.0 and panel_h > 0.0 and hud.room_panel.get_global_rect().end.y <= grid_nav_rect.position.y + 0.5, "caméra portrait : place réservée à la fiche et à la barre basse")
	world.cam_target = world.cam_focus_target
	world.cam_zoom = world.cam_zoom_target
	world._update_camera()
	var panel_top := vp_size.y - panel_h
	var center_px: Vector2 = world.cam.unproject_position(Vector3(main_room.pos.x, 1.4, main_room.pos.y))
	var expected_center := Vector2(vp_size.x * 0.5, (ShopWorld.TOP_BAR_INSET_PX + panel_top) * 0.5)
	check(center_px.distance_to(expected_center) < 1.0, "caméra portrait : centre de l'Accueil entre la barre haute et la fiche (%s, attendu %s)" % [str(center_px), str(expected_center)])
	var visible_room := Rect2(0, ShopWorld.TOP_BAR_INSET_PX, vp_size.x, panel_top - ShopWorld.TOP_BAR_INSET_PX)
	for corner in [Vector3(-7, 3, 4), Vector3(7, 0, -4), Vector3(-7, 0, -4), Vector3(7, 0, 4)]:
		check(visible_room.has_point(world.cam.unproject_position(corner)), "caméra portrait : angle %s visible hors panneaux" % str(corner))
	var sel_outline: Node3D = world.get_selection_outline()
	var sel_mat: ShaderMaterial = null
	var sel_rails := 0
	if sel_outline != null:
		for ch in sel_outline.get_children():
			if ch is MeshInstance3D:
				sel_rails += 1
				if sel_mat == null:
					sel_mat = (ch as MeshInstance3D).material_override as ShaderMaterial
	check(sel_outline != null and sel_outline.visible and sel_rails >= 4 and sel_outline.position.distance_to(Vector3(main_room.pos.x, 0.0, main_room.pos.y)) < 0.001 and sel_mat != null and sel_mat.shader != null and sel_mat.shader.resource_path == "res://shaders/selection_outline.gdshader", "sélection : cadre doré RoomSelectionOutline (shader selection_outline) autour de la pièce inspectée")
	hud._close_room_panel()
	await process_frame
	check(is_zero_approx(world._panel_bottom_inset) and is_zero_approx(world._panel_inset), "caméra : fermeture du panneau réinitialise le cadrage de pièce")
	check(sel_outline != null and not sel_outline.visible, "sélection : cadre RoomSelectionOutline masqué à la fermeture du panneau")
	# Salle verrouillée : le cadre suit la pièce inspectée, puis s'efface au zoom manuel.
	hud.open_room("storage")
	await process_frame
	var storage_room := g.room_def("storage")
	check(sel_outline != null and sel_outline.visible and sel_outline.position.distance_to(Vector3(storage_room.pos.x, 0.0, storage_room.pos.y)) < 0.001, "sélection : cadre déplacé sur une salle verrouillée (storage)")
	world._apply_zoom_delta(0.05)
	check(sel_outline != null and not sel_outline.visible and world._focus_room_id == "", "sélection : cadre masqué quand le joueur zoome manuellement")
	hud._close_room_panel()
	await process_frame
	world.cam_target = world.cam_focus_target
	world.cam_zoom = world.cam_zoom_target
	world._update_camera()
	_test_camera_touch_and_manual_input(world)

	# Cycle interne de la grille (outils/tests uniquement, sans UI joueur) : plante.
	var plant_bd := BuildingCatalog.by_id("deco_plant")
	check(plant_bd != null and world.begin_placement("deco_plant"), "grille interne : demande de placement de la plante")
	check(pm.is_active() and pm.active_mode == "place" and pm.is_preview_valid(), "grille interne : fantôme vert et confirmation possible")
	check(pm.preview.get_ghost_node() != null and pm.preview.is_showing_valid(), "grille interne : fantôme affiché en vert")
	var wall_coord := grid.world_to_cell(Vector3(-6.5, 0, 0))
	pm.set_preview_anchor(wall_coord)
	check(not pm.is_preview_valid() and not pm.preview.is_showing_valid(), "grille interne : fantôme rouge sur un mur")
	check(pm.preview.get_ghost_color() == GridPlacementPreview.COLOR_INVALID, "grille interne : fantôme rouge (couleur invalide)")
	var bad_confirm := pm.confirm_preview()
	check(not _valid(bad_confirm) and g.placed_objects.is_empty() and is_equal_approx(g.money, 5000.0), "grille interne : confirmation sur case invalide refusée, aucun débit")
	pm.set_preview_anchor(anchor_plant)
	check(pm.is_preview_valid(), "grille interne : retour sur case libre → fantôme vert")
	var plant_res := pm.confirm_preview()
	var plant_uid := str(plant_res.get("uid", ""))
	check(_valid(plant_res) and not pm.is_active() and g.placed_objects.size() == 1, "grille interne : confirmation construit l'objet et termine le mode")
	check(is_equal_approx(g.money, 4820.0), "grille interne : paiement débité après validation (5000 → 4820 €)")
	check(plant_uid != "" and grid.get_cell(anchor_plant).occupant_id == plant_uid, "grille interne : cellule de la plante occupée dans la grille")
	check(g.save_game() and FileAccess.file_exists(TycoonGame.save_path), "grille interne : sauvegarde explicite écrite après placement")
	var report_after_plant := world.scan_grid()
	_print_scan_if_bad(report_after_plant, "après plante")
	check(bool(report_after_plant.get("ok", false)) and int(report_after_plant.get("checked_objects", 0)) == 1, "scan monde réel après placement interne : 1 objet, 0 erreur")
	overlay_snap = world.grid_debug_overlay.get_config_snapshot()
	check(int(overlay_snap.get("occupied_cells", 0)) == 0, "overlay debug : aucun rebuild tant que l'overlay reste masqué")
	g.set_grid_debug_visible(true)
	overlay_snap = world.grid_debug_overlay.get_config_snapshot()
	check(int(overlay_snap.get("occupied_cells", 0)) == 1, "overlay debug : cellule occupée par la plante reflétée à l'affichage (1 case verte)")

	# Déplacement puis retrait internes (sans UI).
	check(pm.begin_move(plant_uid), "grille interne : demande de déplacement de la plante")
	check(pm.is_active() and pm.active_mode == "move", "grille interne : mode déplacement actif")
	var move_target := _find_valid_anchor(pm, plant_bd, 0, "reception")
	if move_target == anchor_plant:
		pm.cancel_active()
	else:
		pm.set_preview_anchor(move_target)
		check(pm.is_preview_valid(), "grille interne : cible de déplacement valide")
		var moved_res := pm.confirm_preview()
		check(_valid(moved_res) and not pm.is_active() and grid.get_cell(anchor_plant).state == GridManager.STATE_FREE and grid.get_cell(move_target).occupant_id == plant_uid, "grille interne : déplacement confirme et libère les anciennes cellules")
		check(is_equal_approx(g.money, 4820.0), "grille interne : déplacement sans frais")
	var remove_res := pm.remove_object(plant_uid)
	check(_valid(remove_res) and not pm.is_active() and g.placed_objects.is_empty() and grid.get_cell(anchor_plant).state == GridManager.STATE_FREE, "grille interne : retrait exécuté, cellules libérées")
	check(is_equal_approx(g.money, 4910.0), "grille interne : remboursement 50 % crédité (4820 → 4910 €)")
	check(_visual_for(pm, plant_uid) == null, "grille interne : visuel retiré de la scène")
	overlay_snap = world.grid_debug_overlay.get_config_snapshot()
	check(int(overlay_snap.get("occupied_cells", 0)) == 0, "overlay debug : cellule libérée après retrait, overlay visible mis à jour (0 case occupée)")
	g.set_grid_debug_visible(false)
	var scan_report := world.scan_grid()
	check(bool(scan_report.get("ok", false)) and int(scan_report.get("checked_objects", 0)) == 0, "diagnostic interne : scan sans objet, 0 erreur")

	# Chemin d'entrée réel : touches R, Échap, Entrée et clic droit passent par _handle_placement_input.
	var money_before_keys := g.money
	check(world.begin_placement("deco_plant") and pm.is_preview_valid(), "entrées réelles : placement actif avec aperçu valide")
	var ev_r := InputEventKey.new()
	ev_r.keycode = KEY_R
	ev_r.pressed = true
	check(world._handle_placement_input(ev_r) and pm.is_active() and pm.get_preview_rotation() == 90, "entrées réelles : touche R pivote le fantôme à 90°")
	var ev_esc := InputEventKey.new()
	ev_esc.keycode = KEY_ESCAPE
	ev_esc.pressed = true
	check(world._handle_placement_input(ev_esc) and not pm.is_active(), "entrées réelles : Échap annule le placement interne")
	check(world.begin_placement("deco_plant") and pm.is_active(), "entrées réelles : nouveau placement actif")
	var ev_right := InputEventMouseButton.new()
	ev_right.button_index = MOUSE_BUTTON_RIGHT
	ev_right.pressed = true
	check(world._handle_placement_input(ev_right) and not pm.is_active(), "entrées réelles : clic droit annule le placement")
	check(world.begin_placement("deco_plant") and pm.is_preview_valid(), "entrées réelles : placement actif prêt pour Entrée")
	var ev_enter := InputEventKey.new()
	ev_enter.keycode = KEY_ENTER
	ev_enter.pressed = true
	var enter_ok := world._handle_placement_input(ev_enter)
	var key_uid := ""
	if not g.placed_objects.is_empty():
		key_uid = str((g.placed_objects[0] as Dictionary).get("uid", ""))
	check(enter_ok and not pm.is_active() and g.placed_objects.size() == 1 and is_equal_approx(g.money, money_before_keys - 180.0), "entrées réelles : Entrée confirme et débite 180 €")
	check(_valid(pm.remove_object(key_uid)) and g.placed_objects.is_empty() and bool(world.scan_grid().get("ok", false)), "entrées réelles : retrait interne nettoie l'objet créé au clavier")

	# Déverrouillage de test d'une parcelle extérieure pour vérifier les zones extérieures réelles.
	g.unlocked_rooms["delivery_zone"] = true
	g.room_updated.emit("delivery_zone")
	await process_frame
	var yard_cell := grid.get_cell(grid.world_to_cell(Vector3(-14, 0, 0)))
	check(yard_cell != null and yard_cell.zone_id == "delivery_zone" and yard_cell.zone_type == "exterior", "monde réel : parcelle delivery_zone déverrouillée (zone extérieure)")
	var report1 := world.scan_grid()
	_print_scan_if_bad(report1, "après déverrouillage parcelle")
	check(bool(report1.get("ok", false)), "scan après déverrouillage de la parcelle : 0 erreur")
	var shelf_data := BuildingCatalog.by_id("display_shelf")
	var kiosk_data := BuildingCatalog.by_id("outdoor_kiosk")
	var shelf_anchor := _find_valid_anchor(pm, shelf_data, 90, "reception")
	var kiosk_anchor := _find_valid_anchor(pm, kiosk_data, 0, "delivery_zone")
	check(shelf_anchor.x >= 0 and kiosk_anchor.x >= 0, "cases valides trouvées : présentoir atelier %s, kiosque parcelle %s" % [str(shelf_anchor), str(kiosk_anchor)])
	var money_before_final := g.money
	var r_shelf := pm.place_with_data(shelf_data, shelf_anchor, 90)
	var r_kiosk := pm.place_with_data(kiosk_data, kiosk_anchor, 0)
	check(_valid(r_shelf) and _valid(r_kiosk) and g.placed_objects.size() == 2, "monde réel : présentoir (1×2 à 90°) et kiosque extérieur (2×1 à 0°) placés")
	var shelf_uid_world := str(r_shelf.get("uid", ""))
	var kiosk_uid_world := str(r_kiosk.get("uid", ""))
	var shelf_access_world := grid.get_access_cells(shelf_uid_world)
	var kiosk_access_world := grid.get_access_cells(kiosk_uid_world)
	var access_free_ok := shelf_access_world.size() == 1 and kiosk_access_world.size() == 2
	for ac in shelf_access_world + kiosk_access_world:
		var acell := grid.get_cell(ac)
		if acell == null or acell.state != GridManager.STATE_FREE or grid.access_cell_owner(ac) == "":
			access_free_ok = false
	check(access_free_ok, "monde réel : cellules d'accès revendiquées et laissées libres (présentoir 1, kiosque 2)")
	var own_claim_ignored := shelf_uid_world != "" and kiosk_uid_world != "" and not shelf_access_world.is_empty() and not kiosk_access_world.is_empty() and grid.access_cell_owner(shelf_access_world[0], shelf_uid_world) == "" and grid.access_cell_owner(kiosk_access_world[0], kiosk_uid_world) == ""
	check(own_claim_ignored, "monde réel : revendication d'accès ignorée pour son propre objet")
	overlay_snap = world.grid_debug_overlay.get_config_snapshot()
	check(int(overlay_snap.get("access_cells", 0)) == 0, "overlay debug : aucun rebuild masqué après les placements")
	g.set_grid_debug_visible(true)
	overlay_snap = world.grid_debug_overlay.get_config_snapshot()
	check(int(overlay_snap.get("access_cells", 0)) == 3, "overlay debug : cellules d'accès distinguées à l'affichage (%d)" % int(overlay_snap.get("access_cells", 0)))
	g.set_grid_debug_visible(false)
	check(is_equal_approx(g.money, money_before_final - 700.0 - 900.0), "monde réel : coûts débités (700 € + 900 €)")
	var kiosk_rejected := pm.place_with_data(kiosk_data, kiosk_anchor, 90)
	check(not _valid(kiosk_rejected) and _codes_has(kiosk_rejected, "rotation"), "monde réel : kiosque extérieur refuse la rotation 90°")
	var snap_before := grid.snapshot()
	var report_final := world.scan_grid()
	_print_scan_if_bad(report_final, "avant sauvegarde finale")
	check(bool(report_final.get("ok", false)) and int(report_final.get("checked_objects", 0)) == 2, "scan monde réel avant sauvegarde : 2 objets, 0 erreur")
	check(g.save_game(), "monde réel : sauvegarde écrite")
	var saved_money := g.money

	# Rechargement dans un nouveau monde : grille et visuels identiques, scan propre.
	var g2 := _new_game(506)
	check(g2.load_game(), "monde réel : load_game() réussit")
	check(g2.placed_objects.size() == 2 and is_equal_approx(g2.money, saved_money), "monde réel : 2 objets et solde rechargés")
	var world2 := ShopWorld.new()
	world2.name = "GridWorldReload"
	root.add_child(world2)
	world2.setup(g2)
	await process_frame
	var grid2 := world2.grid_manager
	var pm2 := world2.placement_manager
	check(grid2.get_objects().size() == 2 and pm2.objects_root.get_child_count() == 2 and pm2.restore_issues.is_empty(), "monde réel rechargé : 2 objets et 2 visuels restaurés sans anomalie")
	var snap_after := grid2.snapshot()
	check(snap_after.get("objects", []) == snap_before.get("objects", []), "cycle monde réel : objets identiques (uid, type, ancre, rotation, empreinte, cellules)")
	var occ_before: Array = []
	var occ_after: Array = []
	for c in snap_before.get("non_free_cells", []):
		if str((c as Dictionary).get("state", "")) == GridManager.STATE_OCCUPIED:
			occ_before.append(c)
	for c in snap_after.get("non_free_cells", []):
		if str((c as Dictionary).get("state", "")) == GridManager.STATE_OCCUPIED:
			occ_after.append(c)
	check(occ_after == occ_before and occ_after.size() > 0, "cycle monde réel : cellules occupées identiques après rechargement (%d cellules)" % occ_after.size())
	var report_reload := world2.scan_grid()
	_print_scan_if_bad(report_reload, "après rechargement")
	check(bool(report_reload.get("ok", false)) and int(report_reload.get("checked_objects", 0)) == 2, "scan après rechargement réel : 2 objets, 0 erreur")
	var uid_to_remove := str((snap_before.get("objects", [])[0] as Dictionary).get("uid", ""))
	var rec_before_remove := grid2.get_object(uid_to_remove)
	var cells_removed: Rect2i = rec_before_remove.cells
	check(_valid(pm2.remove_object(uid_to_remove)) and g2.placed_objects.size() == 1, "monde réel rechargé : retrait d'un objet réussi")
	var freed_ok := true
	for coord in grid2.iter_coords(cells_removed):
		if grid2.get_cell(coord).state != GridManager.STATE_FREE:
			freed_ok = false
	check(freed_ok and bool(world2.scan_grid().get("ok", false)), "monde réel rechargé : cellules libérées et scan toujours à 0 erreur")
	# Déverrouillage d'une pièce après chargement : l'objet restant ne doit pas être cassé.
	var remaining_uid := ""
	for raw in g2.placed_objects:
		if typeof(raw) == TYPE_DICTIONARY:
			remaining_uid = str((raw as Dictionary).get("uid", ""))
	var remaining_has_object := remaining_uid != "" and grid2.has_object(remaining_uid)
	var remaining_cells: Rect2i = grid2.get_object(remaining_uid).cells if remaining_has_object else Rect2i()
	var remaining_access_size := grid2.get_access_cells(remaining_uid).size()
	var atelier_cell_before := grid2.get_cell(grid2.world_to_cell(Vector3(14, 0, 0)))
	var atelier_locked_before := atelier_cell_before != null and atelier_cell_before.state == GridManager.STATE_RESERVED and atelier_cell_before.occupant_kind == GridManager.KIND_LOCKED
	var atelier_linked_before := grid2.are_zones_connected("reception", "main_workshop")
	g2.money = 9999.0
	g2.reputation = 20.0
	g2.shop_level_index = 1
	var atelier_unlocked := g2.unlock_room("main_workshop")
	await process_frame
	var atelier_cell_after := grid2.get_cell(grid2.world_to_cell(Vector3(14, 0, 0)))
	var remaining_ok: bool = remaining_has_object and grid2.has_object(remaining_uid) and grid2.get_object(remaining_uid).get("cells", Rect2i()) == remaining_cells and remaining_cells.size.x > 0 and remaining_cells.size.y > 0 and grid2.get_cell(remaining_cells.position).occupant_id == remaining_uid and grid2.get_access_cells(remaining_uid).size() == remaining_access_size and remaining_access_size > 0
	check(atelier_unlocked and atelier_locked_before and atelier_cell_after != null and atelier_cell_after.state == GridManager.STATE_FREE, "zone : Atelier verrouillé (cellules réservées/verrouillées) puis libéré à la construction (état libre)")
	check(remaining_ok and bool(world2.scan_grid().get("ok", false)), "zone : construction de l'Atelier sans casser l'objet déjà placé (cellules, accès et scan conservés)")
	check(grid2.get_zone_entry_cell("reception").x >= 0 and grid2.get_zone_entry_cell("main_workshop").x >= 0, "zone : points d'entrée Accueil et Atelier présents après construction")
	check(not atelier_linked_before and grid2.are_zones_connected("reception", "main_workshop") and grid2.zone_connected_component("reception").has("main_workshop") and not grid2.are_zones_connected("main_workshop", "storage"), "zone : réseau inter-zones — Atelier relié à l'Accueil après construction, stockage verrouillé exclu")
	var atelier_plant_anchor := _find_valid_anchor(pm2, BuildingCatalog.by_id("deco_plant"), 0, "main_workshop")
	check(atelier_plant_anchor.x >= 0 and _valid(pm2.place_with_data(BuildingCatalog.by_id("deco_plant"), atelier_plant_anchor, 0)) and bool(world2.scan_grid().get("ok", false)), "zone : nouvel objet plaçable dans l'Atelier construit (%s)" % str(atelier_plant_anchor))
	# Achat d'un établis en jeu : son ancrage de connectivité apparaît sans rechargement.
	var bench2_sid := str(g2.next_free_bench_slot().get("id", ""))
	var bench2_anchor_before := false
	for anchor in grid2.get_service_anchors():
		if bench2_sid != "" and str(anchor.get("id", "")) == "workbench_" + bench2_sid:
			bench2_anchor_before = true
	g2.money = 9999.0
	g2.shop_level_index = 1
	var bench2_bought := g2.purchase_workbench()
	await process_frame
	var bench2_anchor_after := false
	for anchor in grid2.get_service_anchors():
		if bench2_sid != "" and str(anchor.get("id", "")) == "workbench_" + bench2_sid and str(anchor.get("zone_id", "")) == "main_workshop":
			bench2_anchor_after = true
	check(bench2_sid == "bench_2" and bench2_bought and not bench2_anchor_before and bench2_anchor_after and g2.slot_room_id("bench_2") == "main_workshop" and bool(world2.scan_grid().get("ok", false)), "monde réel : achat d'un établi dans l'Atelier → ancrage main_workshop ajouté sans rechargement (%s achat=%s avant=%s après=%s)" % [bench2_sid, str(bench2_bought), str(bench2_anchor_before), str(bench2_anchor_after)])
	# 3e établi du Petit Atelier : rattaché à l'Atelier principal, ancré sans rechargement.
	var bench3_sid := str(g2.next_free_bench_slot().get("id", ""))
	g2.money = 9999.0
	var bench3_bought := g2.purchase_workbench()
	await process_frame
	var bench3_anchor_after := false
	for anchor in grid2.get_service_anchors():
		if str(anchor.get("id", "")) == "workbench_bench_3" and str(anchor.get("zone_id", "")) == "main_workshop":
			bench3_anchor_after = true
	check(bench3_sid == "bench_3" and bench3_bought and bench3_anchor_after and g2.bench_levels.size() == 3 and bool(world2.scan_grid().get("ok", false)), "monde réel : 3e établi du Petit Atelier acheté → ancrage dans l'Atelier principal et scan à 0 erreur (%s achat=%s ancrage=%s)" % [bench3_sid, str(bench3_bought), str(bench3_anchor_after)])

	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	world.queue_free()
	hud.queue_free()
	g.queue_free()
	world2.queue_free()
	g2.queue_free()
	await process_frame


# ───────────────────────────── 3b. Règles propres au jeu ─────────────────────────────

func _test_game_rules_access_connectivity_constraints() -> void:
	print("[3b] Règles propres au jeu : accès, connectivité, zones verrouillées, contraintes, performance")
	var bench := BuildingCatalog.by_id("waiting_bench")
	var shelf := BuildingCatalog.by_id("display_shelf")
	var kiosk := BuildingCatalog.by_id("outdoor_kiosk")
	var cash := BuildingCatalog.by_id("cash_register")
	var plant := BuildingCatalog.by_id("deco_plant")
	# ── Données : façade, cellules d'accès, contraintes ──
	check(bench != null and bench.has_access_cells() and bench.facade_side == "south" and bench.access_cells.size() == 2, "données : banc 2×1 avec façade sud et 2 cellules d'accès définies dans BuildingData")
	var bench_rot_ok := bench != null and _cell_set(bench.access_cells_for(Vector2i(10, 10), 0)) == _cell_set([Vector2i(10, 11), Vector2i(11, 11)]) and _cell_set(bench.access_cells_for(Vector2i(10, 10), 90)) == _cell_set([Vector2i(11, 10), Vector2i(11, 11)]) and _cell_set(bench.access_cells_for(Vector2i(10, 10), 180)) == _cell_set([Vector2i(10, 9), Vector2i(11, 9)]) and _cell_set(bench.access_cells_for(Vector2i(10, 10), 270)) == _cell_set([Vector2i(9, 10), Vector2i(9, 11)])
	check(bench_rot_ok, "données : cellules d'accès du banc tournées avec sa façade (0°, 90°, 180°, 270°)")
	var shelf_rot_ok := shelf != null and shelf.access_cells.size() == 1 and shelf.facade_side == "south" and _cell_set(shelf.access_cells_for(Vector2i(4, 4), 0)) == _cell_set([Vector2i(4, 6)]) and _cell_set(shelf.access_cells_for(Vector2i(4, 4), 90)) == _cell_set([Vector2i(6, 4)])
	check(shelf_rot_ok, "données : présentoir 1×2, accès tourné (sud → (4,6), est → (6,4))")
	check(kiosk != null and kiosk.access_cells.size() == 2 and cash != null and cash.access_cells.size() == 2, "données : kiosque et caisse ont leurs cellules d'accès définies dans BuildingData")
	check(cash != null and cash.required_zone_ids.has("main_workshop") and cash.required_zone_ids.has("reception") and cash.max_distance_from_entry_cells == 4 and cash.placement_rules_text().contains("accès") and cash.placement_rules_text().contains("max de l'entrée"), "données : caisse — zones requises et distance max à l'entrée configurables dans BuildingData (%s)" % (cash.placement_rules_text() if cash != null else ""))
	check(plant != null and not plant.has_access_cells() and plant.facade_side == "south", "données : décoration sans cellule d'accès autorisée (façade par défaut)")
	var rot_outside_ok := true
	if bench != null:
		for rr in [0, 90, 180, 270]:
			var fp: Rect2i = bench.footprint_rect(Vector2i.ZERO, rr)
			for ac in bench.access_cells_for(Vector2i.ZERO, rr):
				if fp.has_point(ac):
					rot_outside_ok = false
	check(rot_outside_ok, "données : cellules d'accès hors empreinte pour les 4 rotations")
	var bad_inside := _make_data("bad_inside", 2, 1, {"zones": ["interior"]})
	bad_inside.access_cells = _cells_array([Vector2i(0, 0)])
	check(not bad_inside.is_valid_config(), "données : cellule d'accès dans l'empreinte refusée par la validation")
	var bad_side := _make_data("bad_side", 2, 1, {"zones": ["interior"]})
	bad_side.access_cells = _cells_array([Vector2i(0, 1), Vector2i(1, 1)])
	bad_side.facade_side = "north"
	check(not bad_side.is_valid_config(), "données : cellule d'accès hors de la façade déclarée refusée")
	var bad_dup := _make_data("bad_dup", 2, 1, {"zones": ["interior"]})
	bad_dup.access_cells = _cells_array([Vector2i(0, 1), Vector2i(0, 1)])
	check(not bad_dup.is_valid_config(), "données : cellule d'accès dupliquée refusée")
	var bad_facade := _make_data("bad_facade", 1, 1, {"zones": ["interior"]})
	bad_facade.facade_side = "up"
	check(not bad_facade.is_valid_config(), "données : façade inconnue refusée")
	var bad_entry := _make_data("bad_entry", 1, 1, {"zones": ["interior"]})
	bad_entry.max_distance_from_entry_cells = -1
	check(not bad_entry.is_valid_config(), "données : distance maximale négative refusée")
	var bad_zone_id := _make_data("bad_zone_id", 1, 1, {"zones": ["interior"]})
	bad_zone_id.required_zone_ids = _strings_array([""])
	check(not bad_zone_id.is_valid_config(), "données : identifiant de zone requis vide refusé")
	var usable_ok := true
	for bd in [bench, shelf, kiosk, cash]:
		if bd == null or not bd.is_valid_config() or not bd.has_access_cells():
			usable_ok = false
	check(usable_ok and BuildingCatalog.load_errors().is_empty(), "données : 4 objets utilisables du catalogue valides avec cellules d'accès")

	# ── Cellules d'accès : objet utilisable ──
	var grid_a := _new_rule_grid()
	var pm_a := _new_manager(null, grid_a)
	var access_data := _make_data("access_obj", 2, 1, {"zones": ["interior"]})
	access_data.access_cells = _cells_array([Vector2i(0, 1), Vector2i(1, 1)])
	access_data.facade_side = "south"
	var ra := pm_a.place_with_data(access_data, Vector2i(2, 2), 0)
	var uid_a := str(ra.get("uid", ""))
	var acc_a := access_data.access_cells_for(Vector2i(2, 2), 0)
	check(_valid(ra) and uid_a != "" and _cell_set(acc_a) == _cell_set([Vector2i(2, 3), Vector2i(3, 3)]), "accès : objet 2×1 placé, cellules d'accès (2,3) et (3,3) calculées depuis BuildingData")
	var claims_ok := grid_a.get_access_cells(uid_a).size() == 2
	for c in acc_a:
		var cl := grid_a.get_cell(c)
		if cl == null or cl.state != GridManager.STATE_FREE or grid_a.access_cell_owner(c) != uid_a:
			claims_ok = false
	check(claims_ok, "accès : cellules d'accès laissées à l'état libre et revendiquées par l'objet")
	check(grid_a.get_object(uid_a).get("access_cells", []).size() == 2 and not grid_a.occupy(Rect2i(2, 3, 1, 1), "intrus", GridManager.KIND_PLACED, "x", {}) and grid_a.get_cell(Vector2i(2, 3)).state == GridManager.STATE_FREE and grid_a.get_cell(Vector2i(2, 3)).occupant_id == "", "accès : occupation directe d'une cellule d'accès refusée atomiquement par GridManager")
	var plant_data := _make_data("plant_obj", 1, 1, {"zones": ["interior"]})
	var r_on_acc := pm_a.place_with_data(plant_data, Vector2i(2, 3), 0)
	check(not _valid(r_on_acc) and _codes_has(r_on_acc, "access") and _reasons(r_on_acc).contains("accès"), "accès : plante sur cellule d'accès refusée (code access, raison cellule d'accès) (%s)" % _reasons(r_on_acc))
	var north_acc := _make_data("north_acc", 1, 1, {"zones": ["interior"]})
	north_acc.access_cells = _cells_array([Vector2i(0, -1)])
	north_acc.facade_side = "north"
	var r_share := pm_a.place_with_data(north_acc, Vector2i(2, 4), 0)
	check(not _valid(r_share) and _codes_has(r_share, "access") and _reasons(r_share).contains("déjà utilisée"), "accès : deux objets ne peuvent pas partager la même cellule d'accès")
	var east_acc := _make_data("east_acc", 1, 1, {"zones": ["interior"]})
	east_acc.access_cells = _cells_array([Vector2i(1, 0)])
	east_acc.facade_side = "east"
	var r_locked_acc := pm_a.place_with_data(east_acc, Vector2i(7, 5), 0)
	check(not _valid(r_locked_acc) and _codes_has(r_locked_acc, "access") and (_reasons(r_locked_acc).contains("verrouillée") or _reasons(r_locked_acc).contains("hors de la zone")), "accès : cellule d'accès en zone verrouillée refusée (%s)" % _reasons(r_locked_acc))
	var r_move_ok := pm_a.move_object(uid_a, Vector2i(2, 5), 0)
	check(_valid(r_move_ok) and grid_a.get_cell(Vector2i(2, 3)).state == GridManager.STATE_FREE and grid_a.access_cell_owner(Vector2i(2, 3)) == "" and grid_a.access_cell_owner(Vector2i(3, 3)) == "" and grid_a.access_cell_owner(Vector2i(2, 6)) == uid_a and grid_a.access_cell_owner(Vector2i(3, 6)) == uid_a, "accès : déplacement libère les anciennes cellules d'accès et revendique les nouvelles")
	check(_cell_set(grid_a.get_access_cells(uid_a)) == _cell_set([Vector2i(2, 6), Vector2i(3, 6)]), "accès : enregistrement des nouvelles cellules d'accès après déplacement")
	var plant_far := pm_a.place_with_data(plant_data, Vector2i(5, 6), 0)
	check(_valid(plant_far), "accès : objet témoin placé sur (5,6) pour bloquer un futur déplacement")
	var r_move_bad := pm_a.move_object(uid_a, Vector2i(5, 5), 0)
	var still_ok: bool = grid_a.has_object(uid_a) and grid_a.get_object(uid_a).get("cells", Rect2i()) == Rect2i(2, 5, 2, 1) and grid_a.access_cell_owner(Vector2i(2, 6)) == uid_a and grid_a.access_cell_owner(Vector2i(3, 6)) == uid_a
	check(not _valid(r_move_bad) and _codes_has(r_move_bad, "access") and still_ok, "accès : déplacement refusé si une cellule d'accès est occupée, objet et accès d'origine conservés")
	var r_remove := pm_a.remove_object(uid_a)
	check(_valid(r_remove) and not grid_a.has_object(uid_a) and grid_a.access_cell_owner(Vector2i(2, 6)) == "" and grid_a.access_cell_owner(Vector2i(3, 6)) == "", "accès : retrait libère les revendications de cellules d'accès")
	pm_a.queue_free()

	# ── Connectivité : couper la passage est refusé ──
	var grid_c := GridManager.new()
	grid_c.configure(Vector2.ZERO, 6, 3, 1.0)
	grid_c.add_zone("salle", Rect2i(0, 0, 6, 3), "interior", true)
	grid_c.add_entry_anchor("entry", "Entrée", "salle", Vector2i(0, 1))
	grid_c.add_footprint_anchor_rect("comptoir", "Comptoir", "salle", Rect2i(5, 0, 1, 3))
	var pm_c := _new_manager(null, grid_c)
	var pillar := _make_data("pillar", 1, 1, {"zones": ["interior"]})
	var r_c0 := pm_c.place_with_data(pillar, Vector2i(2, 0), 0)
	var r_c1 := pm_c.place_with_data(pillar, Vector2i(2, 1), 0)
	check(_valid(r_c0) and _valid(r_c1), "connectivité : deux piliers laissent encore un passage (ligne 2 libre)")
	var r_cut := pm_c.place_with_data(pillar, Vector2i(2, 2), 0)
	check(not _valid(r_cut) and _codes_has(r_cut, "connectivity") and _reasons(r_cut).contains("bloque le passage"), "connectivité : troisième pilier coupant le seul chemin restant refusé (« bloque le passage ») (%s)" % _reasons(r_cut))
	check(grid_c.get_cell(Vector2i(2, 2)).state == GridManager.STATE_FREE and grid_c.get_cell(Vector2i(0, 1)).occupant_id == "", "connectivité : refus sans aucune occupation ni modification de la grille")
	var r_entry := pm_c.place_with_data(pillar, Vector2i(0, 1), 0)
	check(not _valid(r_entry) and _codes_has(r_entry, "connectivity") and _reasons(r_entry).contains("bloque le passage"), "connectivité : objet sur la case d'entrée refusé (« bloque le passage »)")
	pm_c.queue_free()
	# Deux objets à cellules d'accès (étagères / zone d'attente) doivent rester reliés entre eux.
	var grid_m := GridManager.new()
	grid_m.configure(Vector2.ZERO, 7, 3, 1.0)
	grid_m.add_zone("salle", Rect2i(0, 0, 7, 3), "interior", true)
	var pm_m := _new_manager(null, grid_m)
	var shelf_a := _make_data("shelf_a", 1, 1, {"zones": ["interior"]})
	shelf_a.facade_side = "east"
	shelf_a.access_cells = _cells_array([Vector2i(1, 0)])
	var shelf_b := _make_data("shelf_b", 1, 1, {"zones": ["interior"]})
	shelf_b.facade_side = "west"
	shelf_b.access_cells = _cells_array([Vector2i(-1, 0)])
	var r_sa := pm_m.place_with_data(shelf_a, Vector2i(0, 0), 0)
	var r_sb := pm_m.place_with_data(shelf_b, Vector2i(6, 0), 0)
	check(_valid(r_sa) and _valid(r_sb) and grid_m.access_cell_owner(Vector2i(1, 0)) == str(r_sa.get("uid", "")) and grid_m.access_cell_owner(Vector2i(5, 0)) == str(r_sb.get("uid", "")), "connectivité : étagères opposées avec cellules d'accès reliées par le couloir")
	var barrier := _make_data("barrier_col", 1, 3, {"zones": ["interior"]})
	var r_barrier := pm_m.place_with_data(barrier, Vector2i(3, 0), 0)
	check(not _valid(r_barrier) and _codes_has(r_barrier, "connectivity") and _reasons(r_barrier).contains("bloque le passage"), "connectivité : cloison coupant le chemin entre deux étagères refusée (« bloque le passage ») (%s)" % _reasons(r_barrier))
	check(grid_m.get_cell(Vector2i(3, 1)).state == GridManager.STATE_FREE and grid_m.has_object(str(r_sa.get("uid", ""))) and grid_m.has_object(str(r_sb.get("uid", ""))), "connectivité : refus de la cloison sans modifier les objets ni la grille")
	pm_m.queue_free()

	# ── Contraintes de zone par BuildingData ──
	var grid_z := GridManager.new()
	grid_z.configure(Vector2.ZERO, 12, 8, 1.0)
	grid_z.add_zone("salle", Rect2i(0, 0, 8, 8), "interior", true)
	grid_z.add_zone("accueil", Rect2i(8, 0, 4, 8), "interior", true)
	grid_z.add_entry_anchor("entry_salle", "Entrée salle", "salle", Vector2i(1, 4))
	grid_z.add_entry_anchor("entry_accueil", "Entrée accueil", "accueil", Vector2i(9, 5))
	var pm_z := _new_manager(null, grid_z)
	var caisse := _make_data("caisse_test", 2, 1, {"zones": ["interior"]})
	caisse.access_cells = _cells_array([Vector2i(0, 1), Vector2i(1, 1)])
	caisse.facade_side = "south"
	caisse.required_zone_ids = _strings_array(["accueil"])
	caisse.max_distance_from_entry_cells = 2
	var rz_wrong := pm_z.validate_placement(caisse, Vector2i(2, 2), 0)
	check(not _valid(rz_wrong) and _codes_has(rz_wrong, "required_zone") and _reasons(rz_wrong).contains("Zone incompatible"), "contraintes : objet réservé à une zone refusé ailleurs (code required_zone)")
	var rz_far := pm_z.validate_placement(caisse, Vector2i(8, 0), 0)
	check(not _valid(rz_far) and _codes_has(rz_far, "entry_distance") and _reasons(rz_far).contains("Trop loin de l'entrée"), "contraintes : objet trop loin de l'entrée refusé (code entry_distance) (%s)" % _reasons(rz_far))
	var rz_near := pm_z.validate_placement(caisse, Vector2i(8, 3), 0)
	check(_valid(rz_near), "contraintes : même objet valide dans sa zone et près de l'entrée (BuildingData)")
	var rz_default := _make_data("sans_contrainte", 2, 1, {"zones": ["interior"]})
	var rz_other := pm_z.validate_placement(rz_default, Vector2i(2, 2), 0)
	check(_valid(rz_other), "contraintes : aucune contrainte en dur — un autre BuildingData identique sans contraintes est accepté dans la salle")
	check(grid_z.zones_share_edge("salle", "accueil") and grid_z.are_zones_connected("salle", "accueil") and grid_z.zone_connected_component("salle").has("accueil") and not grid_z.zones_share_edge("salle", "salle"), "zones : zones adjacentes débloquées reliées par le réseau (arête partagée)")
	grid_z.set_zone_unlocked("accueil", false)
	check(not grid_z.are_zones_connected("salle", "accueil") and not grid_z.zone_connected_component("salle").has("accueil"), "zones : zone verrouillée coupe le lien inter-zones sans toucher aux autres zones")
	grid_z.set_zone_unlocked("accueil", true)
	var grid_no_entry := GridManager.new()
	grid_no_entry.configure(Vector2.ZERO, 6, 4, 1.0)
	grid_no_entry.add_zone("salle", Rect2i(0, 0, 6, 4), "interior", true)
	var pm_no_entry := _new_manager(null, grid_no_entry)
	var rz_no_entry := pm_no_entry.validate_placement(caisse, Vector2i(2, 1), 0)
	check(not _valid(rz_no_entry) and _codes_has(rz_no_entry, "entry_distance") and _reasons(rz_no_entry).contains("Entrée de zone introuvable"), "contraintes : entrée de zone absente → refus explicite, jamais de passage silencieux (%s)" % _reasons(rz_no_entry))
	pm_no_entry.queue_free()
	pm_z.queue_free()

	# ── Zones verrouillées : déverrouillage sans casser ──
	var grid_l := _new_rule_grid()
	var pm_l := _new_manager(null, grid_l)
	var obj_l := _make_data("obj_l", 1, 1, {"zones": ["interior"]})
	var rl0 := pm_l.place_with_data(obj_l, Vector2i(2, 2), 0)
	var locked_cell := grid_l.get_cell(Vector2i(8, 5))
	check(_valid(rl0) and locked_cell != null and locked_cell.state == GridManager.STATE_RESERVED and locked_cell.occupant_kind == GridManager.KIND_LOCKED, "zones : pièce non achetée en cellules réservées/verrouillées (kind locked)")
	grid_l.set_zone_unlocked("verrou", true)
	var unlocked_cell := grid_l.get_cell(Vector2i(8, 0))
	var rl1 := pm_l.place_with_data(obj_l, Vector2i(8, 5), 0)
	check(unlocked_cell.state == GridManager.STATE_FREE and unlocked_cell.occupant_kind == "" and _valid(rl1) and grid_l.get_cell(Vector2i(8, 5)).occupant_id == str(rl1.get("uid", "")), "zones : déverrouillage rend les cellules constructibles et accepte un placement")
	var uid_l0 := str(rl0.get("uid", ""))
	check(uid_l0 != "" and grid_l.has_object(uid_l0) and grid_l.get_cell(Vector2i(2, 2)).occupant_id == uid_l0 and bool(pm_l.scan_scene().get("ok", false)), "zones : objet déjà placé conservé après déverrouillage (scan 0 erreur)")
	pm_l.queue_free()
	# Scan des ancrages fixes même sans objet placé : un chemin coupé est signalé.
	var grid_f := GridManager.new()
	grid_f.configure(Vector2.ZERO, 6, 3, 1.0)
	grid_f.add_zone("salle", Rect2i(0, 0, 6, 3), "interior", true)
	grid_f.add_entry_anchor("entry", "Entrée", "salle", Vector2i(0, 1))
	grid_f.add_footprint_anchor_rect("comptoir", "Comptoir", "salle", Rect2i(5, 0, 1, 3))
	for z in range(3):
		grid_f.set_cell_forbidden(Vector2i(2, z), true)
	var pm_f := _new_manager(null, grid_f)
	var rep_f := pm_f.scan_scene()
	var fixed_path_found := false
	for e in rep_f.get("errors", []):
		if typeof(e) == TYPE_DICTIONARY and str((e as Dictionary).get("type", "")) == "path_blocked" and str((e as Dictionary).get("detail", "")).contains("bloque le passage"):
			fixed_path_found = true
	check(not bool(rep_f.get("ok", true)) and int(rep_f.get("checked_objects", -1)) == 0 and fixed_path_found, "scan : ancrages fixes coupés signalés path_blocked même sans objet placé")
	pm_f.queue_free()

	# ── Performance : aperçu validé seulement au changement de cellule ──
	var grid_p := _new_rule_grid()
	var pm_p := _new_manager(null, grid_p)
	var prev_data := _make_data("preview_access", 2, 1, {"zones": ["interior"]})
	prev_data.access_cells = _cells_array([Vector2i(0, 1), Vector2i(1, 1)])
	prev_data.facade_side = "south"
	check(pm_p.begin_place_data(prev_data, Vector2i(2, 2), 0) and pm_p.is_preview_valid(), "performance : aperçu initial valide (accès compatibles)")
	var validations0 := pm_p.get_preview_validation_count()
	var prev_events: Array = []
	pm_p.preview_updated.connect(func(_res: Dictionary): prev_events.append(1))
	var builds0 := pm_p.preview.get_tile_build_count()
	var tiles0 := pm_p.preview.get_tile_count()
	pm_p.set_preview_anchor(Vector2i(2, 2))
	pm_p.set_preview_anchor(Vector2i(2, 2))
	check(pm_p.get_preview_validation_count() == validations0 and prev_events.is_empty(), "performance : même cellule cible → aucune revalidation et aucun événement")
	pm_p.set_preview_anchor(Vector2i(3, 2))
	check(pm_p.get_preview_validation_count() == validations0 + 1 and prev_events.size() == 1 and pm_p.preview.get_tile_build_count() == builds0 and pm_p.preview.get_tile_count() == tiles0, "performance : changement de cellule → une seule validation, pool de dalles réutilisé (%d dalles)" % tiles0)
	check(pm_p.preview.get_access_tile_count() == 2, "aperçu : cellules d'accès affichées avec des dalles distinctes (%d)" % pm_p.preview.get_access_tile_count())
	pm_p.rotate_preview()
	check(pm_p.get_preview_validation_count() == validations0 + 2 and pm_p.preview.get_tile_build_count() == builds0 + 1, "performance : rotation → une validation et reconstruction du pool de dalles seulement")
	pm_p.cancel_active()
	pm_p.queue_free()
