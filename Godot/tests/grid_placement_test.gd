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
	var paths: Array[String] = []
	for base in SAVE_FILES:
		paths.append(base)
		paths.append(base + ".bak")
		paths.append(base + ".tmp")
		paths.append(base + ".bak.tmp")
	for p in paths:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run() -> void:
	print("=== Tests Grid Placement System — Electronics Repair Tycoon (Godot) ===")
	var real_save := "user://savegame.json"
	var real_save_before := FileAccess.get_file_as_string(real_save) if FileAccess.file_exists(real_save) else ""
	TycoonGame.save_path = TEST_SAVE
	_cleanup_test_saves()
	_test_catalog_and_dimensions()
	await _test_scene_obstacle_wall_and_rotations()
	await _test_validator_preview_move_remove_scan()
	await _test_save_load_and_v1_migration()
	await _test_real_world_and_hud()
	_cleanup_test_saves()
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


func _find_error(report: Dictionary, error_type: String) -> Dictionary:
	for e in report.get("errors", []):
		if typeof(e) == TYPE_DICTIONARY and str((e as Dictionary).get("type", "")) == error_type:
			return e as Dictionary
	return {}


func _has_error_type(report: Dictionary, error_type: String) -> bool:
	return not _find_error(report, error_type).is_empty()


func _row_keys(rows: Array) -> Array:
	var out: Array = []
	for r in rows:
		if typeof(r) == TYPE_DICTIONARY and (r as Dictionary).has("key"):
			out.append(str((r as Dictionary).get("key", "")))
	return out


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
	check(all.size() == 4, "catalogue : 4 bâtiments déclarés (plante, banc, présentoir, kiosque)")
	check(BuildingCatalog.has("deco_plant") and BuildingCatalog.has("waiting_bench") and BuildingCatalog.has("display_shelf") and BuildingCatalog.has("outdoor_kiosk"), "catalogue : identifiants attendus présents")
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

	var grid := _fresh_grid(false)
	var obstacles := grid.rebuild_obstacles_from_scene(scene_root)
	check(obstacles == 1, "scan scène : 1 obstacle détecté (calque 8 uniquement, calque 2 ignoré)")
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
	check(typeof(parsed) == TYPE_DICTIONARY and int((parsed as Dictionary).get("save_version", 0)) == 2, "sauvegarde au format version 2")
	check(typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).get("placed_objects", null) is Array and ((parsed as Dictionary).get("placed_objects", []) as Array).size() == 3, "champ additif placed_objects écrit (3 entrées)")

	var g2 := _new_game(203)
	check(g2.load_game(), "load_game() recharge la sauvegarde v2")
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

	# Migration : ancienne sauvegarde v1 sans placed_objects.
	var v1_data: Dictionary = (parsed as Dictionary).duplicate(true)
	v1_data.erase("placed_objects")
	v1_data["save_version"] = 1
	var f := FileAccess.open(TEST_V1_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(v1_data, "\t"))
	f.close()
	TycoonGame.save_path = TEST_V1_SAVE
	var g3 := _new_game(204)
	var loaded_v1 := g3.load_game()
	check(loaded_v1, "migration : sauvegarde v1 (sans placed_objects) toujours chargeable")
	check(g3.placed_objects.is_empty() and is_equal_approx(g3.money, money_before), "migration v1 → v2 : placed_objects vide par défaut, argent et progression conservés")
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


# ───────────────────────────── 5. Monde réel + HUD + sauvegarde ─────────────────────────────

func _test_real_world_and_hud() -> void:
	print("[5] Monde réel : grille 56×32, obstacles auto, scan existant, HUD PLACER, sauvegarde")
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
	await process_frame

	check(world.grid_manager != null and world.placement_manager != null, "monde : GridManager et PlacementManager créés par ShopWorld.setup")
	var grid := world.grid_manager
	var pm := world.placement_manager
	check(grid.cols == 56 and grid.rows == 32 and is_equal_approx(grid.cell_size, 1.0) and grid.cells.size() == 1792, "grille réelle : 56×32 cases de 1 m (1792 cellules)")
	check(grid.origin == Vector2(-35, -4), "grille réelle : origine monde (-35, -4) alignée sur le complexe")
	var main_cell := grid.get_cell(grid.world_to_cell(Vector3(0, 0, 0)))
	check(main_cell != null and main_cell.zone_id == "main_workshop" and main_cell.zone_type == "interior", "zone atelier principal reconnue (intérieur)")
	var storage_cell := grid.get_cell(grid.world_to_cell(Vector3(0, 0, 8)))
	check(storage_cell != null and storage_cell.zone_id == "storage" and storage_cell.state == GridManager.STATE_RESERVED and storage_cell.occupant_kind == GridManager.KIND_LOCKED, "pièce verrouillée (stockage) : cellules réservées")
	var ring_cell := grid.get_cell(grid.world_to_cell(Vector3(-6.5, 0, 0)))
	check(ring_cell != null and ring_cell.state == GridManager.STATE_RESERVED and ring_cell.occupant_kind == GridManager.KIND_OBSTACLE, "mur périphérique : cellules réservées comme obstacles depuis la scène")
	var counter_cell := grid.get_cell(grid.world_to_cell(Vector3(0, 0, -2.5)))
	check(counter_cell != null and counter_cell.occupant_kind == GridManager.KIND_OBSTACLE, "comptoir fixe de l'atelier : volume réservé détecté")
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
				if gc != null and gc.zone_id == "main_workshop" and bool(gc.rules.get("unlocked", false)):
					group_obstacle_cell = coord
					break
	check(group_obstacle_count > 0, "obstacles du groupe grid_obstacles lus depuis le décor réel de la scène (%d)" % group_obstacle_count)
	var r_group := pm.validate_placement(BuildingCatalog.by_id("deco_plant"), group_obstacle_cell, 0)
	check(group_obstacle_cell.x >= 0 and not _valid(r_group) and _codes_has(r_group, "obstacle"), "placement refusé sur un décor fixe taggé grid_obstacles (%s)" % str(group_obstacle_cell))
	check(grid.count_state(GridManager.STATE_FREE) > 100, "cellules libres dans le complexe : %d" % grid.count_state(GridManager.STATE_FREE))
	var anchor_plant := _find_valid_anchor(pm, BuildingCatalog.by_id("deco_plant"), 0, "main_workshop")
	check(anchor_plant.x >= 0, "au moins une case libre valide pour la plante dans l'atelier principal (%s)" % str(anchor_plant))
	var anchor_shelf := _find_valid_anchor(pm, BuildingCatalog.by_id("display_shelf"), 0, "main_workshop")
	check(anchor_shelf.x >= 0, "au moins une case libre valide pour le présentoir 1×2 dans l'atelier (%s)" % str(anchor_shelf))
	var anchor_bench := _find_valid_anchor(pm, BuildingCatalog.by_id("waiting_bench"), 0, "main_workshop")
	check(anchor_bench.x >= 0, "au moins une case libre valide pour le banc 2×1 dans l'atelier (%s)" % str(anchor_bench))

	var report0 := world.scan_grid()
	_print_scan_if_bad(report0, "contenu existant")
	check(bool(report0.get("ok", false)) and int(report0.get("error_count", 0)) == 0 and int(report0.get("checked_objects", 0)) == 0, "scan complet du contenu existant : 0 erreur (aucun objet placé, 1792 cellules)")
	check(pm.restore_issues.is_empty(), "aucun objet fixe existant n'est entré dans la grille comme objet plaçable")

	# UI : onglet PLACER, lignes et barre de placement.
	check(hud.tab_buttons.has("placement") and GameHUD.TABS.size() == 8, "HUD : 8e onglet PLACER présent")
	hud._set_menu_open(true)
	hud._switch_tab("placement")
	await process_frame
	check(hud.menu_open and hud.active_tab == "placement", "HUD : onglet PLACER ouvert dans le menu")
	var rows := g.get_menu_rows("placement")
	var keys := _row_keys(rows)
	check(keys.has("place_new_deco_plant") and keys.has("place_new_waiting_bench") and keys.has("place_new_display_shelf") and keys.has("place_new_outdoor_kiosk") and keys.has("place_scan"), "HUD : catalogue complet + bouton scanner dans l'onglet PLACER")
	check(hud.placement_bar != null and not hud.placement_bar.visible, "HUD : barre de placement masquée au repos")
	# Demande de placement depuis le menu ouvert : le menu se ferme et la barre apparaît.
	check(g.request_placement("waiting_bench"), "HUD : demande de placement du banc depuis le menu")
	check(not hud.menu_open and pm.is_active() and pm.active_mode == "place", "HUD : demande lancée → menu fermé, mode placement actif")
	check(hud.placement_bar.visible and hud.placement_title.text.contains("Banc d'attente"), "HUD : barre de placement visible avec le nom du bâtiment")
	check(pm.is_preview_valid() and not hud.placement_confirm_btn.disabled, "HUD : fantôme initial valide, bouton PLACER actif")
	hud._on_placement_cancel_pressed()
	check(not pm.is_active() and not hud.placement_bar.visible and not hud.menu_open, "HUD : bouton ANNULER ferme le mode placement et masque la barre")
	check(is_equal_approx(g.money, 5000.0) and g.placed_objects.is_empty(), "HUD : annulation sans débit ni objet créé")

	# Cycle HUD complet : plante.
	check(g.request_placement("deco_plant"), "HUD : demande de placement de la plante")
	check(pm.is_active() and pm.is_preview_valid() and hud.placement_bar.visible and not hud.placement_confirm_btn.disabled, "HUD : fantôme vert et confirmation possible")
	check(pm.preview.get_ghost_node() != null and pm.preview.is_showing_valid() and hud.placement_status.text.contains("valide"), "HUD : statut « placement valide » affiché (%s)" % hud.placement_status.text)
	var wall_coord := grid.world_to_cell(Vector3(-6.5, 0, 0))
	pm.set_preview_anchor(wall_coord)
	check(not pm.is_preview_valid() and not pm.preview.is_showing_valid() and hud.placement_confirm_btn.disabled, "HUD : fantôme rouge sur un mur → bouton PLACER désactivé")
	check(pm.preview.get_ghost_color() == GridPlacementPreview.COLOR_INVALID, "HUD : fantôme rouge (couleur invalide)")
	check(hud.placement_status.text.contains("Refusé") and hud.placement_status.text.contains("mur"), "HUD : raison de refus affichée dans la barre (%s)" % hud.placement_status.text)
	var bad_confirm := pm.confirm_preview()
	check(not _valid(bad_confirm) and g.placed_objects.is_empty() and is_equal_approx(g.money, 5000.0), "HUD : confirmation sur case invalide refusée, aucun débit")
	pm.set_preview_anchor(anchor_plant)
	check(pm.is_preview_valid() and not hud.placement_confirm_btn.disabled, "HUD : retour sur case libre → fantôme vert")
	hud._on_placement_confirm_pressed()
	var plant_uid := ""
	if not g.placed_objects.is_empty():
		plant_uid = str((g.placed_objects[0] as Dictionary).get("uid", ""))
	check(not pm.is_active() and not hud.placement_bar.visible and g.placed_objects.size() == 1, "HUD : clic sur PLACER construit l'objet et ferme la barre")
	check(is_equal_approx(g.money, 4820.0), "HUD : paiement débité après validation (5000 → 4820 €)")
	check(plant_uid != "" and grid.get_cell(anchor_plant).occupant_id == plant_uid, "HUD : cellule de la plante occupée dans la grille")
	check(FileAccess.file_exists(TycoonGame.save_path), "HUD : sauvegarde automatique écrite après placement")
	var report_after_plant := world.scan_grid()
	_print_scan_if_bad(report_after_plant, "après plante")
	check(bool(report_after_plant.get("ok", false)) and int(report_after_plant.get("checked_objects", 0)) == 1, "scan monde réel après placement HUD : 1 objet, 0 erreur")

	# Demande de déplacement puis retrait via les signaux du jeu.
	check(g.request_move_placement(plant_uid), "HUD : demande de déplacement de la plante")
	check(pm.is_active() and pm.active_mode == "move" and hud.placement_bar.visible and hud.placement_title.text.begins_with("Déplacer"), "HUD : mode déplacement actif avec titre « Déplacer »")
	var move_target := _find_valid_anchor(pm, BuildingCatalog.by_id("deco_plant"), 0, "main_workshop")
	if move_target == anchor_plant:
		pm.cancel_active()
	else:
		pm.set_preview_anchor(move_target)
		check(pm.is_preview_valid(), "HUD : cible de déplacement valide")
		hud._on_placement_confirm_pressed()
		check(not pm.is_active() and grid.get_cell(anchor_plant).state == GridManager.STATE_FREE and grid.get_cell(move_target).occupant_id == plant_uid, "HUD : déplacement confirme et libère les anciennes cellules")
		check(is_equal_approx(g.money, 4820.0), "HUD : déplacement sans frais")
	check(g.request_remove_placement(plant_uid), "HUD : demande de retrait de la plante")
	check(not pm.is_active() and g.placed_objects.is_empty() and grid.get_cell(anchor_plant).state == GridManager.STATE_FREE, "HUD : retrait exécuté, cellules libérées")
	check(is_equal_approx(g.money, 4910.0), "HUD : remboursement 50 % crédité (4820 → 4910 €)")
	check(_visual_for(pm, plant_uid) == null, "HUD : visuel retiré de la scène")
	# Scan depuis le menu (signal de diagnostic).
	g.request_grid_scan()
	check(bool(world.last_scan_report.get("ok", false)), "HUD : bouton scanner → rapport sans erreur")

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
	check(world._handle_placement_input(ev_esc) and not pm.is_active() and not hud.placement_bar.visible, "entrées réelles : Échap annule le placement et masque la barre")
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
	check(g.request_remove_placement(key_uid) and g.placed_objects.is_empty() and bool(world.scan_grid().get("ok", false)), "entrées réelles : retrait via signal nettoie l'objet créé au clavier")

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
	var shelf_anchor := _find_valid_anchor(pm, shelf_data, 90, "main_workshop")
	var kiosk_anchor := _find_valid_anchor(pm, kiosk_data, 0, "delivery_zone")
	check(shelf_anchor.x >= 0 and kiosk_anchor.x >= 0, "cases valides trouvées : présentoir atelier %s, kiosque parcelle %s" % [str(shelf_anchor), str(kiosk_anchor)])
	var money_before_final := g.money
	var r_shelf := pm.place_with_data(shelf_data, shelf_anchor, 90)
	var r_kiosk := pm.place_with_data(kiosk_data, kiosk_anchor, 0)
	check(_valid(r_shelf) and _valid(r_kiosk) and g.placed_objects.size() == 2, "monde réel : présentoir (1×2 à 90°) et kiosque extérieur (2×1 à 0°) placés")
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

	world.queue_free()
	hud.queue_free()
	g.queue_free()
	world2.queue_free()
	g2.queue_free()
	await process_frame
