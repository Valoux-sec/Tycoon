extends SceneTree

const TestHelpers := preload("res://tests/test_helpers.gd")
## Test de fumée headless : simulation pure, sauvegarde, progression, monde 3D et HUD.

const MainScript := preload("res://scripts/main.gd")

var checks: int = 0
var failures: int = 0

class FailingConversionGame extends TycoonGame:
	func _apply_loaded_data(_data: Dictionary) -> bool:
		return false

class InvalidConversionGame extends TycoonGame:
	func _apply_loaded_data(data: Dictionary) -> bool:
		if not super._apply_loaded_data(data):
			return false
		employees = [123]
		return true

class SaveFailingMigrationGame extends TycoonGame:
	func save_game() -> bool:
		return false

class BackupFailingMigrationGame extends TycoonGame:
	func _create_migration_backup(_source_path: String, _source_version: int) -> String:
		return ""

class SaveFailingGame extends TycoonGame:
	func save_game() -> bool:
		return false

class CatastrophicWriteFailureGame extends TycoonGame:
	func save_game() -> bool:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
		return false

class MainReplaceFailingGame extends TycoonGame:
	func _replace_file_atomic(_tmp_abs: String, target_abs: String) -> bool:
		if target_abs == ProjectSettings.globalize_path(save_path):
			return false
		return super._replace_file_atomic(_tmp_abs, target_abs)

class QuitTestMain extends "res://scripts/main.gd":
	## Double de test : branche les signaux du HUD et intercepte la sortie réelle.
	var quit_count: int = 0
	func _ready() -> void:
		_bind_hud_quit_signals()
	func _commit_quit() -> void:
		quit_count += 1
	func _exit_tree() -> void:
		pass

func _initialize() -> void:
	_run.call_deferred()

func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  [OK]   " + msg)
	else:
		failures += 1
		printerr("  [FAIL] " + msg)

func _clean_saves() -> void:
	var cleaner := TycoonGame.new()
	cleaner.delete_save_files()
	cleaner.free()

func _find_menu_row(rows: Array, key: String) -> Dictionary:
	for raw in rows:
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("key", "")) == key:
			return raw
	return {}

func _write_text(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()

func _toast_count_containing(hud: GameHUD, needle: String) -> int:
	var count := 0
	if hud == null or hud.toast_box == null:
		return 0
	var lower_needle := needle.to_lower()
	for panel in hud.toast_box.get_children():
		var hit := str((panel as Control).get_meta("toast_text", "")).to_lower().contains(lower_needle)
		if not hit:
			for raw in panel.find_children("*", "Label", true, false):
				if (raw as Label).text.to_lower().contains(lower_needle):
					hit = true
		if not hit:
			for raw in panel.find_children("*", "RichTextLabel", true, false):
				if (raw as RichTextLabel).get_parsed_text().to_lower().contains(lower_needle):
					hit = true
		if hit:
			count += 1
	return count

func _res_files(dir_path: String, extensions: Array) -> Array:
	var out: Array = []
	for fname in DirAccess.get_files_at(dir_path):
		if extensions.is_empty() or extensions.has(fname.get_extension()):
			out.append(dir_path.path_join(fname))
	for sub in DirAccess.get_directories_at(dir_path):
		out.append_array(_res_files(dir_path.path_join(sub), extensions))
	return out

func _make_legacy_v2(money: float = 5000.0) -> Dictionary:
	return {
		"godot_port": true, "save_version": 2, "saved_at": Time.get_unix_time_from_system(),
		"money": money, "reputation": 150.0, "level": 9, "xp": 9999,
		"workshops_count": 2, "employees_count": 2, "clients_served": 30, "repairs_completed": 31,
		"shop_level_index": 6, "cash_desk_level": 2,
		"purchased_ids": ["training_apple", "tool_precision"],
		"completed_trainings": ["training_android"],
		"unlocked_rooms": ["main_workshop", "reception"],
		"room_items": {"main_workshop": ["workbench"]},
		"room_item_levels": {"main_workshop": {"chair": 3}},
		"bench_levels": {"bench_1": 4, "bench_2": 1},
		"bench_staff": {"bench_1": "tech_intern", "bench_2": "cashier_starter"},
		"bench_jobs": {}, "bench_completed": {},
		"employees": [
			{"id": "tech_old", "role_id": "tech_intern", "role_type": "technician", "level": 6, "speed": 9.0, "quality": 9.0, "daily_wage": 999.0},
			{"id": "cash_old", "role_id": "cashier_starter", "role_type": "cashier", "level": 4, "speed": 9.0, "quality": 9.0, "daily_wage": 999.0},
		],
		"customers": [],
		"contracts_active": {"contract_start": {"remaining": 120.0, "progress": 99}},
		"contracts_completed": ["contract_tablets"],
		"daily_last_day": -1, "daily_streak": 0,
		"weather_mask": 2, "time_of_day": "dusk",
		"express_slots": [], "express_auto": false,
		"ops": {"satisfaction": 0.7, "reviews_received": 4, "review_history": [], "pending_warranty": 1, "warranty_timer": 15.0},
		"customer_counter": 30, "job_counter": 40,
	}

func _make_true_v1_data(money: float = 2750.0) -> Dictionary:
	## Format réellement écrit par la version 1 : sans placed_objects ni daily_*, avec express_* et anciens compteurs ops.
	return {
		"godot_port": true, "save_version": 1, "saved_at": Time.get_unix_time_from_system(),
		"money": money, "reputation": 85.0, "level": 4, "xp": 350,
		"workshops_count": 2, "employees_count": 2, "clients_served": 12, "repairs_completed": 13,
		"shop_level_index": 2, "cash_desk_level": 1,
		"purchased_ids": ["training_apple", "tool_precision"],
		"completed_trainings": ["training_android", "training_apple"],
		"unlocked_rooms": ["main_workshop", "reception"],
		"room_items": {"main_workshop": ["workbench", "chair"], "reception": ["reception_decor"]},
		"bench_levels": {"bench_1": 3, "bench_2": 1},
		"bench_staff": {"bench_1": "tech_intern", "bench_2": "cashier_starter"},
		"bench_jobs": {}, "bench_completed": {},
		"employees": [
			{"id": "tech_v1", "role_id": "tech_junior", "role_type": "technician", "level": 5, "speed": 2.0, "quality": 2.0, "daily_wage": 200.0},
			{"id": "cash_v1", "role_id": "cashier_senior", "role_type": "cashier", "level": 2, "speed": 2.0, "quality": 2.0, "daily_wage": 200.0},
		],
		"customers": [{"id": "cust_v1", "name": "Client v1", "arrived": true, "segment_id": "segment_gamers", "budget": 3.0, "patience_mult": 0.0, "rep_mult": 4.0, "max_patience": 60.0, "patience": 30.0, "device_ids": ["PhoneScreen"], "place": {"kind": "queue", "index": 0}, "need_id": "need_old"}],
		"contracts_active": {"contract_start": {"remaining": 90.0, "progress": 50}},
		"contracts_completed": ["contract_gamers"],
		"express_slots": [{"active": true, "remaining": 10.0}], "express_auto": true,
		"weather_mask": 1, "time_of_day": "day",
		"ops": {"satisfaction": 0.64, "reviews_received": 6, "review_history": [{"rating": 4.2, "text": "Bon travail", "category": "Smartphone", "device_id": "PhoneScreen"}], "pending_warranty": 1, "warranty_timer": 30.0, "warranty_claims": 2, "successful_repairs": 11, "quality_score": 0.81, "last_review_rating": "Bien", "active_market_event": "", "objective_cycle": 3},
		"customer_counter": 12, "job_counter": 15,
	}

func _find_first_button(node: Node) -> Button:
	if node == null:
		return null
	if node is Button:
		return node as Button
	for ch in node.get_children():
		var found := _find_first_button(ch)
		if found != null:
			return found
	return null

func _root_child_count(parent: Node, exact_name: String) -> int:
	## Compte les enfants directs portant exactement ce nom (noms uniques attendus).
	if parent == null:
		return 0
	var n := 0
	for ch in parent.get_children():
		if str(ch.name) == exact_name:
			n += 1
	return n

func _sign_star_xs(ext: Node) -> Array:
	## Abscisses distinctes des étoiles de l'enseigne (barres et cœurs à y = 0,86 ; Godot renomme les homonymes).
	var xs: Array = []
	if ext == null:
		return xs
	for ch in ext.get_children():
		if not (ch is MeshInstance3D) or absf((ch as Node3D).position.y - 0.86) > 0.01:
			continue
		var sx := (ch as Node3D).position.x
		var seen := false
		for v in xs:
			if absf(float(v) - sx) <= 0.02:
				seen = true
				break
		if not seen:
			xs.append(sx)
	return xs

func _count_label3d(root_node: Node) -> int:
	## Compte les Label3D dans un sous-arbre (la map 3D ne doit plus en contenir).
	if root_node == null:
		return 0
	return root_node.find_children("*", "Label3D", true, false).size()

func _srgb_channel(c: float) -> float:
	return c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4)

func _relative_luminance(c: Color) -> float:
	return 0.2126 * _srgb_channel(c.r) + 0.7152 * _srgb_channel(c.g) + 0.0722 * _srgb_channel(c.b)

func _contrast_ratio(a: Color, b: Color) -> float:
	var la := _relative_luminance(a)
	var lb := _relative_luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

func _run() -> void:
	print("=== Smoke test — Electronics Repair Tycoon (Godot) ===")
	var real_save := "user://savegame.json"
	var real_save_before := FileAccess.get_file_as_string(real_save) if FileAccess.file_exists(real_save) else ""
	# Les tests utilisent leur propre fichier : la sauvegarde réelle du joueur n'est jamais touchée.
	TycoonGame.save_path = "user://savegame_test.json"
	_clean_saves()
	_test_pure_simulation()
	_test_loop_start_fixes()
	_test_reputation_quality_segments()
	_test_demand_cadence_and_bench_gain()
	_test_save_load()
	_test_p0_save_protection()
	_test_save_io_failures_and_ops_validation()
	_test_progression_and_actions()
	_test_audit_regressions()
	_test_gameplay_fixes()
	_test_simplified_design()
	await _test_p1_menus_and_balance()
	await _test_p0_hud_and_portrait()
	await _test_quit_and_autosave_failures()
	await _test_world_and_hud()
	await _test_world_p1_fixes()
	await _test_annex_circulation()
	_test_world_long_run()
	await _test_upgrade_visuals()
	await _test_module_preview()
	await _test_module_preview_hud()
	await _test_intro_and_resume()
	await _test_mobile_purchases()
	await _test_room_staff_hud()
	await _test_sculpta_fallback()
	_clean_saves()
	var real_save_after := FileAccess.get_file_as_string(real_save) if FileAccess.file_exists(real_save) else ""
	check(real_save_after == real_save_before, "vraie sauvegarde du joueur inchangée (savegame.json)")
	print("=== %d vérifications, %d échec(s) ===" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_pure_simulation() -> void:
	print("[1] Simulation pure (sans monde 3D)")
	var game := TycoonGame.new()
	game.setup(4242)
	game.start_fresh(false)
	check(is_equal_approx(game.money, 750.0), "argent de départ = 750 €")
	check(game.active_seats() == 3, "3 places d'attente au départ")
	check(str(game.bench_staff.get("bench_1", "")) == TycoonGame.FREE_AGENT, "le gérant gratuit occupe bench_1")
	var start_money := game.money
	var start_rep := game.reputation
	var paid := [0]
	game.repair_paid.connect(func(_b, _p, _r, _x, _cn, _dn): paid[0] += 1)
	var steps := 0
	while steps < 4000 and game.repairs_completed < 3:
		game.tick(0.1)
		steps += 1
	check(game.repairs_completed >= 3, "3 réparations terminées en %.0f s simulées (réel : %d)" % [steps * 0.1, game.repairs_completed])
	check(paid[0] == game.repairs_completed, "signal repair_paid émis pour chaque réparation")
	check(game.clients_served >= 3, "clients servis : %d" % game.clients_served)
	check(game.money > start_money, "argent gagné : %.2f € → %.2f €" % [start_money, game.money])
	check(game.reputation > start_rep, "réputation en hausse : %.2f → %.2f" % [start_rep, game.reputation])
	check(game.xp > 0, "XP gagnés : %d" % game.xp)
	check(int(game.ops.reviews_received) >= 3, "avis clients enregistrés : %d" % int(game.ops.reviews_received))
	check(game.customer_counter >= 3, "clients générés : %d" % game.customer_counter)
	check(not (game.free_seats() > 0 and game.queue_occupancy() > 0), "promotion file → siège : aucun siège libre avec des clients debout (%d libre(s), %d en file)" % [game.free_seats(), game.queue_occupancy()])
	# Un établi sans technicien met sa réparation en pause.
	var g4 := TycoonGame.new()
	g4.setup(515)
	g4.start_fresh(false)
	TestHelpers.add_full_money(g4)
	TestHelpers.add_full_reputation(g4)
	g4.upgrade_shop()
	g4.purchase_workbench()
	g4.hire_technician("tech_apprentice")
	g4.bench_jobs["bench_2"] = {"job_id": "job_pause", "customer_id": "cust_pause", "device_id": str(g4.c.devices[0].id), "base_time": 100.0, "remaining": 100.0, "price": 10.0, "quoted": 10.0}
	g4._tick_benches(1.0)
	check(is_equal_approx(float(g4.bench_jobs["bench_2"].remaining), 100.0), "établi sans technicien : réparation en pause")
	g4.delete_save_files()
	g4.free()
	for tab in ["shop", "workbenches", "tools", "contracts", "system"]:
		var rows: Array = game.get_menu_rows(tab)
		check(rows.size() >= 2, "onglet %s : %d lignes" % [tab, rows.size()])
	check(game.get_menu_rows("training").is_empty() and game.get_menu_rows("employees").is_empty(), "onglet formation fusionné, plus d'onglet employés : le personnel s'embauche dans la fiche pièce")
	check(game.get_room_staff_rows("reception").size() >= 6 and game.get_room_staff_rows("main_workshop").size() >= 2 and game.get_room_staff_rows("storage").is_empty(), "personnel : embauche dans la fiche de l'Accueil (caissiers + techniciens hybrides) et de l'Atelier, nulle part ailleurs")
	game.free()

func _test_loop_start_fixes() -> void:
	print("[1b] Début de boucle : accueil, 2e établi, licenciement, salaires")
	_clean_saves()
	# Accueil : un caissier accepte un client en file même si les sièges sont pleins et l'établi occupé.
	var g := TycoonGame.new()
	g.setup(1234)
	g.start_fresh(false)
	check(g.hire_cashier("cashier_host"), "accueil : caissier embauché")
	var dev_id := str(g.c.devices[0].id)
	g.bench_jobs["bench_1"] = {"job_id": "job_busy", "customer_id": "cust_repair", "device_id": dev_id, "base_time": 10.0, "remaining": 10.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "in_progress"}
	for i in g.active_seats():
		var seated := _make_test_customer("cust_seat_%d" % i, dev_id)
		seated.place = {"kind": "seat", "index": i}
		seated.intake_complete = true
		g.customers.append(seated)
	var queued := _make_test_customer("cust_queue", dev_id)
	g.customers.append(queued)
	check(g.free_seats() == 0 and g.bench_jobs.get("bench_1") != null and not g.is_employee_busy(TycoonGame.FREE_AGENT), "accueil : cas limite sièges pleins et établi occupé")
	g._assign_intakes()
	check(g.intakes.size() == 1 and str(g.intakes[0].customer_id) == "cust_queue", "accueil : client en file pris en charge malgré sièges pleins et établi occupé")
	var cash_id := str(g.cashier_employees()[0].id)
	check(g.fire_employee(cash_id), "accueil : caissier licencié")
	check(g.intakes.is_empty() and not bool(queued.is_in_intake), "accueil : client en cours d'accueil libéré après licenciement")
	check(not g.fire_employee(TycoonGame.FREE_AGENT) and not g.fire_employee("inconnu"), "licenciement : gérant gratuit et identifiant inconnu refusés")
	g.delete_save_files()
	g.free()

	# 2e établi : disponible dès le Petit Atelier, sans la Réserve.
	var g2 := TycoonGame.new()
	g2.setup(4321)
	g2.start_fresh(false)
	check(not g2.purchase_workbench() and g2.bench_levels.size() == 1, "2e établi : refusé au Garage (capacité 1)")
	var slot2: Dictionary = g2.slot_def("bench_2")
	check(g2.unlocked_rooms.has("reception") and not g2.unlocked_rooms.has("main_workshop") and g2.room_def("reception").pos == Vector2.ZERO and g2.room_def("main_workshop").pos == Vector2(14, 0), "départ : Accueil construit à (0,0), Atelier à construire à (14,0)")
	check(str(slot2.get("gating_room", "")) == "main_workshop" and g2.room_def("main_workshop").slots.has("bench_2") and not g2.room_def("storage").slots.has("bench_2"), "2e établi : emplacement rattaché à l'Atelier principal")
	check(g2.is_room_unlocked_for_slot("bench_2") and g2.slot_room_id("bench_2") == "reception" and is_zero_approx(g2.slot_floor_y("bench_2")) and not g2.can_unlock_room("storage"), "2e établi : hybride dans l'Accueil, accessible sans la Réserve")
	var b1_pos: Vector2 = g2.slot_world_pos("bench_1")
	var b2_pos: Vector2 = g2.slot_world_pos("bench_2")
	check(b2_pos.distance_to(b1_pos) >= 1.8 and absf(b2_pos.x) <= 6.2 and absf(b2_pos.y) <= 3.3, "2e établi : posé dans l'Accueil hybride, espacé du 1er")
	g2.reputation = 20.0
	g2.money = 1600.0
	check(g2.upgrade_shop() and g2.shop_level_index == 1, "2e établi : passage au Petit Atelier (800 €)")
	check(g2.purchase_workbench() and g2.bench_levels.has("bench_2") and is_zero_approx(g2.money), "2e établi : acheté dès le Petit Atelier (1 600 € au total)")
	var slot3: Dictionary = g2.slot_def("bench_3")
	var slot2_local: Vector2 = slot2.get("local", slot2.pos)
	var slot3_local: Vector2 = slot3.get("local", slot3.pos)
	var slot3_ready: bool = str(slot3.get("gating_room", "")) == "main_workshop" and g2.room_def("main_workshop").slots.has("bench_3") and not g2.room_def("storage").slots.has("bench_3") and g2.is_room_unlocked_for_slot("bench_3") and absf(slot3_local.x) <= 6.2 and absf(slot3_local.y) <= 3.3 and slot3_local.distance_to(slot2_local) >= 1.8
	check(slot3_ready and str(g2.next_free_bench_slot().get("id", "")) == "bench_3", "3e établi : rattaché à l'Atelier principal et accessible au Petit Atelier")
	var no_overlap := true
	var item_sizes := {"table": Vector2(1.1, 0.72), "monitor": Vector2(1.0, 0.62), "machine": Vector2(0.85, 0.6), "bench": Vector2(1.2, 0.65), "plant": Vector2(0.84, 0.84), "cabinet": Vector2(1.0, 0.62), "shelf": Vector2(1.55, 0.62), "chair": Vector2(0.66, 0.64)}
	for it in g2.room_build_items("main_workshop"):
		var sz: Vector2 = item_sizes.get(str(it.type), Vector2(0.8, 0.8)) * Vector2(float(it.scale.x), float(it.scale.z))
		var frect := Rect2(float(it.local.x) - sz.x * 0.5, float(it.local.y) - sz.y * 0.5, sz.x, sz.y)
		for sp in [slot2_local, slot3_local]:
			if frect.intersects(Rect2(sp.x - 0.79, sp.y - 0.41, 1.58, 0.85)):
				no_overlap = false
	check(no_overlap, "2e et 3e établis : aucun chevauchement avec le mobilier de l'Atelier principal")
	g2.money = 800.0
	check(g2.purchase_workbench() and g2.bench_levels.has("bench_3") and g2.bench_levels.size() == 3 and is_zero_approx(g2.money), "3e établi : acheté au Petit Atelier (800 €)")
	check(g2.max_benches() == 3 and g2.max_technicians() == 3 and str(g2.next_free_bench_slot().get("id", "")) == "bench_4" and not g2.is_room_unlocked_for_slot("bench_4"), "3e établi : capacité 3 atteinte, l'établi suivant exige la Réserve")
	g2.money = 1200.0
	g2.reputation = 20.0
	var unlock_atelier: bool = g2.can_unlock_room("main_workshop") and g2.unlock_room("main_workshop")
	var atelier_room: Dictionary = g2.room_def("main_workshop")
	var slot1_local: Vector2 = g2.slot_def("bench_1").get("local", Vector2(3.5, 0.8))
	var atelier_expected: Vector2 = atelier_room.pos + slot1_local
	var atelier_expected2: Vector2 = atelier_room.pos + slot2_local
	check(unlock_atelier and g2.unlocked_rooms.has("main_workshop") and g2.slot_room_id("bench_1") == "main_workshop" and g2.slot_room_id("bench_3") == "main_workshop" and g2.slot_world_pos("bench_1").distance_to(atelier_expected) < 0.01 and g2.slot_world_pos("bench_2").distance_to(atelier_expected2) < 0.01 and g2.slot_floor_y("bench_1") > 0.1 and g2.room_items.get("main_workshop", {}).has("workbench"), "Atelier construit : les étais 1 à 3 quittent l'Accueil pour l'Atelier, plus de réparation dans l'Accueil")
	g2.money = 800.0
	check(not g2.purchase_workbench() and g2.bench_levels.size() == 3, "3e établi : 4e établi refusé au Petit Atelier")
	g2.delete_save_files()
	g2.free()

	# Licenciement : le premier technicien peut être licencié, le gérant gratuit revient.
	var g3 := TycoonGame.new()
	g3.setup(2468)
	g3.start_fresh(false)
	check(str(g3.bench_staff.get("bench_1", "")) == TycoonGame.FREE_AGENT, "licenciement : gérant gratuit présent au départ")
	check(g3.hire_technician("tech_apprentice") and not g3.bench_staff.values().has(TycoonGame.FREE_AGENT), "licenciement : le premier technicien remplace le gérant gratuit")
	var tech_id := str(g3.tech_employees()[0].id)
	var fire_row: Dictionary = {}
	for row in _tech_staff_rows(g3):
		if str(row.get("secondary_key", "")) == "tech_fire_" + tech_id:
			fire_row = row
	var fire_act: Callable = fire_row.get("secondary_action", Callable())
	check(not fire_row.is_empty() and str(fire_row.get("key", "")) == "tech_promo_" + tech_id and bool(fire_row.get("secondary_danger", false)) and str(fire_row.get("secondary_button", "")) == "LICENCIER" and fire_act.is_valid(), "licenciement : action regroupée sur la carte de l'employé avec confirmation")
	g3.bench_jobs["bench_1"] = {"job_id": "job_fire", "customer_id": "cust_fire", "device_id": dev_id, "base_time": 10.0, "remaining": 5.0, "price": 10.0, "quoted": 10.0, "material_cost": 0.0}
	check(g3.fire_employee(tech_id), "licenciement : premier technicien licencié")
	check(g3.tech_employees().is_empty() and g3.bench_jobs.get("bench_1") == null, "licenciement : technicien retiré et réparation en cours libérée")
	check(str(g3.bench_staff.get("bench_1", "")) == TycoonGame.FREE_AGENT and g3.is_bench_staffed("bench_1"), "licenciement : le gérant gratuit reprend l'établi 1")
	var can_rehire := false
	for row in _tech_staff_rows(g3):
		if str(row.get("key", "")) == "tech_hire" and bool(row.get("can_act", false)):
			can_rehire = true
	check(can_rehire, "licenciement : embauche de nouveau possible")
	g3.delete_save_files()
	g3.free()

	# Salaires : affichés et annoncés par minute, grades fixes.
	var g4 := TycoonGame.new()
	g4.setup(1357)
	g4.start_fresh(false)
	var hire_sub_tech := ""
	var hire_sub_cash := ""
	for row in g4.get_room_staff_rows("reception"):
		if str(row.get("key", "")) == "tech_hire":
			hire_sub_tech = str(row.get("subtitle", ""))
		elif str(row.get("key", "")) == "cashier_hire":
			hire_sub_cash = str(row.get("subtitle", ""))
	check(hire_sub_tech.contains("/min") and hire_sub_cash.contains("/min") and not hire_sub_tech.contains("/jour") and not hire_sub_cash.contains("/jour"), "salaires : embauche affichée par minute")
	check(hire_sub_tech.contains("remplace le gérant gratuit"), "salaires : l'embauche du 1er technicien annonce le remplacement du gérant gratuit")
	var toasts: Array = []
	g4.toast_requested.connect(func(text, _kind): toasts.append(str(text)))
	check(g4.hire_technician("tech_apprentice"), "salaires : technicien embauché pour le test")
	var tech_row_sub := ""
	for row in _tech_staff_rows(g4):
		if str(row.get("key", "")).begins_with("tech_promo_"):
			tech_row_sub = str(row.get("subtitle", ""))
	check(tech_row_sub.contains("Salaire") and tech_row_sub.contains("/min") and not tech_row_sub.contains("/jour"), "salaires : fiche employé par minute (%s)" % tech_row_sub)
	var tech4 := str(g4.tech_employees()[0].id)
	check(g4.promote_technician("tech_technician", tech4), "salaires : promotion du technicien (grade supérieur)")
	var wage_toast := ""
	for t in toasts:
		if str(t).contains("salaire"):
			wage_toast = str(t)
	check(wage_toast.contains("/min") and not wage_toast.contains("/jour"), "salaires : toast de promotion par minute (%s)" % wage_toast)
	var jour_hits := 0
	for tab in ["shop", "workbenches", "tools", "contracts", "system"]:
		for row in g4.get_menu_rows(tab):
			for field in ["title", "subtitle", "price", "reason"]:
				if str(row.get(field, "")).contains("/jour"):
					jour_hits += 1
	for staff_room in ["reception", "main_workshop"]:
		for row in g4.get_room_staff_rows(staff_room):
			for field in ["title", "subtitle", "price", "reason"]:
				if str(row.get(field, "")).contains("/jour"):
					jour_hits += 1
	check(jour_hits == 0, "salaires : aucun libellé « /jour » dans les menus ni dans le personnel des pièces")
	g4.delete_save_files()
	g4.free()

	# Licenciement d'un caissier pendant un encaissement : le gérant gratuit reprend et encaisse.
	var g5 := TycoonGame.new()
	g5.setup(9753)
	g5.start_fresh(false)
	check(g5.hire_cashier("cashier_host"), "encaissement : caissier embauché")
	var dev5 := str(g5.c.devices[0].id)
	var cust5 := _make_test_customer("cust_checkout", dev5)
	cust5.arrived = true
	cust5.intake_complete = true
	cust5.checkout_pending = true
	cust5.checkout_ready = true
	cust5.checkout_timer = 0.0
	g5.customers.append(cust5)
	g5.bench_completed["bench_1"] = {"job_id": "job_done", "customer_id": "cust_checkout", "device_id": dev5, "base_time": 10.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "completed"}
	g5._assign_checkouts()
	var cash_id5 := str(g5.cashier_employees()[0].id)
	check(g5.checkouts.size() == 1 and str(g5.checkouts[0].employee_id) == cash_id5, "encaissement : caissier en cours d'encaissement")
	var money_after_fire5 := g5.money
	check(g5.fire_employee(cash_id5) and g5.checkouts.is_empty(), "encaissement : caissier licencié, encaissement libéré")
	g5._tick_reception(5.0)
	check(g5.repairs_completed == 1 and g5.clients_served == 1 and g5.money > money_after_fire5 and g5.customers.is_empty() and g5.bench_completed.get("bench_1") == null, "encaissement : le gérant gratuit reprend et encaisse")
	g5.delete_save_files()
	g5.free()

	# Licenciement du seul technicien pendant une réparation : le gérant gratuit reprend et répare le client.
	var g6 := TycoonGame.new()
	g6.setup(8642)
	g6.start_fresh(false)
	check(g6.hire_technician("tech_apprentice"), "reprise : technicien embauché")
	var dev6 := str(g6.c.devices[0].id)
	var cust6 := _make_test_customer("cust_repair_live", dev6)
	cust6.intake_complete = true
	g6.customers.append(cust6)
	g6._tick_benches(0.1)
	check(g6.bench_jobs.get("bench_1") != null and str(g6.bench_jobs["bench_1"].customer_id) == "cust_repair_live", "reprise : réparation lancée par le technicien")
	var tech6 := str(g6.tech_employees()[0].id)
	check(g6.fire_employee(tech6) and g6.bench_jobs.get("bench_1") == null and str(g6.bench_staff.get("bench_1", "")) == TycoonGame.FREE_AGENT, "reprise : technicien licencié, gérant gratuit réinstallé")
	var steps6 := 0
	while steps6 < 600 and g6.repairs_completed < 1:
		g6._tick_benches(0.1)
		g6._tick_reception(0.1)
		steps6 += 1
	check(g6.repairs_completed == 1 and g6.clients_served == 1 and g6.customers.is_empty(), "reprise : le gérant gratuit répare puis encaisse le client (%.1f s)" % (steps6 * 0.1))
	g6.delete_save_files()
	g6.free()

func _test_reputation_quality_segments() -> void:
	print("[1c] Qualité, réputation, 3 segments et seuils")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(505)
	g.start_fresh(false)
	var dev: Dictionary = g.c.devices[0]
	g._report_repair_operations(dev, 2.0, 0.0, str(dev.id))
	var rating_q2 := float(g.ops.review_history[0].rating)
	g._report_repair_operations(dev, 9.0, 0.0, str(dev.id))
	var rating_q9 := float(g.ops.review_history[0].rating)
	check(is_equal_approx(rating_q2, rating_q9), "avis : qualité au-delà de ×2 sans effet (%.2f)" % rating_q9)
	check(int(g.ops.pending_warranty) == 0, "avis : qualité maximale compense une patience nulle")
	var low := TycoonGame.new()
	low.setup(508)
	low.start_fresh(false)
	low._report_repair_operations(dev, 0.80, 0.0, str(dev.id))
	low._report_repair_operations(dev, 1.0, 0.0, str(dev.id))
	check(int(low.ops.pending_warranty) == 2, "avis : qualité et patience basses déclenchent la garantie")
	check(absf(low.reputation - (10.0 - 2.0 * TycoonEconomy.BAD_REVIEW_REP_PENALTY)) < 0.01, "réputation : deux avis <3,3 = -%s (%s)" % [low.fmt_num(2.0 * TycoonEconomy.BAD_REVIEW_REP_PENALTY, 1), low.fmt_num(low.reputation, 2)])
	low.reputation = 100.0
	low._resolve_warranty()
	check(absf((100.0 - low.reputation) - TycoonEconomy.WARRANTY_REP_PENALTY) < 0.01, "réputation : garantie -%s" % low.fmt_num(TycoonEconomy.WARRANTY_REP_PENALTY, 0))
	low.reputation = 100.0
	low.customers.append({"id": "cust_loss", "name": "Test", "place": {"kind": "seat", "index": 0}})
	low._lose_customer_at(0)
	check(absf((100.0 - low.reputation) - TycoonEconomy.LOST_CUSTOMER_REP_PENALTY) < 0.01, "réputation : client perdu -%s" % low.fmt_num(TycoonEconomy.LOST_CUSTOMER_REP_PENALTY, 0))
	low.free()
	# Patience : note plus haute, bouche-à-oreille positif.
	var p := TycoonGame.new()
	p.setup(506)
	p.start_fresh(false)
	var dev_p: Dictionary = p.c.devices[0]
	p._report_repair_operations(dev_p, 1.15, 1.0, str(dev_p.id))
	var rating_hi := float(p.ops.review_history[0].rating)
	check(rating_hi >= 4.3 and int(p.ops.pending_warranty) == 0, "avis : bonne qualité + patience pleine = avis positif (%.2f)" % rating_hi)
	var sat_a := TycoonEconomy.review_rating(1.0, 0.0)
	var sat_mid := TycoonEconomy.review_rating(1.0, 0.5)
	var sat_b := TycoonEconomy.review_rating(1.0, 1.0)
	check(is_equal_approx(sat_b - sat_a, TycoonEconomy.RATING_PATIENCE_WEIGHT), "avis : la patience contribue à la note (%.2f → %.2f)" % [sat_a, sat_b])
	check(TycoonEconomy.warranty_triggered(sat_a) and not TycoonEconomy.warranty_triggered(sat_mid) and not TycoonEconomy.warranty_triggered(sat_b), "avis : patience moyenne sans garantie, patience nulle → garantie (seuil 3,4)")
	check(TycoonEconomy.review_kind(4.5) == "success" and TycoonEconomy.review_kind(4.49) == "info" and TycoonEconomy.review_kind(3.4) == "info" and TycoonEconomy.review_kind(3.39) == "warning", "avis : catégorie visuelle alignée sur les seuils métier (4,5 / 3,4)")
	check(is_equal_approx(TycoonEconomy.quality_rep_multiplier(0.7), TycoonEconomy.QUALITY_REP_MIN) and is_equal_approx(TycoonEconomy.quality_rep_multiplier(2.0), TycoonEconomy.QUALITY_REP_MAX) and is_equal_approx(TycoonEconomy.quality_rep_multiplier(9.0), TycoonEconomy.QUALITY_REP_MAX), "réputation : multiplicateur de qualité borné (×0,8..×1,25)")
	# Segments : exactement 3 profils, valeurs bornées.
	var c := TycoonGame.new()
	c.setup(507)
	c.start_fresh(false)
	check(c.c.segments.size() == 3, "clients : 3 profils (Particuliers, Gamers, Entreprises)")
	var seg_ids: Array = []
	var max_budget := 0.0
	var max_rep_mult := 0.0
	for seg in c.c.segments:
		seg_ids.append(str(seg.id))
		max_budget = maxf(max_budget, float(seg.budget))
		max_rep_mult = maxf(max_rep_mult, float(seg.rep_mult))
	check(seg_ids == ["segment_individuals", "segment_gamers", "segment_business"], "clients : identifiants des 3 profils")
	check(max_budget <= TycoonGame.MAX_SEGMENT_BUDGET + 0.001 and max_rep_mult <= TycoonGame.MAX_SEGMENT_REP_MULT + 0.001, "segments : budgets ≤ ×2,0 et multiplicateurs ≤ ×1,5 (max ×%.2f / ×%.2f)" % [max_budget, max_rep_mult])
	var seg_helper := c.clamp_segment_stats({"budget": 5.0, "rep_mult": 3.0, "patience_mult": 0.0})
	check(is_equal_approx(float(seg_helper.budget), TycoonGame.MAX_SEGMENT_BUDGET) and is_equal_approx(float(seg_helper.rep_mult), TycoonGame.MAX_SEGMENT_REP_MULT) and float(seg_helper.patience_mult) >= 0.1, "segments : clamp unique au spawn, au chargement et au checkout")
	# Seuils : boutique (5), caisse (2), segments (3), pièces, contrats.
	var thresholds: Array = []
	for lvl in c.c.shop_levels:
		thresholds.append(float(lvl.rep))
	for lvl in c.c.cash_desk_levels:
		thresholds.append(float(lvl.rep))
	for seg in c.c.segments:
		thresholds.append(float(seg.rep))
	for room in c.c.rooms:
		thresholds.append(float(room.rep))
	for ct in c.c.contracts:
		thresholds.append(float(ct.rep_req))
	var max_threshold := 0.0
	var bad_thresholds := 0
	for th in thresholds:
		max_threshold = maxf(max_threshold, float(th))
		if float(th) < 0.0 or float(th) > TycoonGame.MAX_REPUTATION + 0.001:
			bad_thresholds += 1
	check(bad_thresholds == 0 and max_threshold <= TycoonGame.MAX_REPUTATION + 0.001 and max_threshold >= 1200.0, "seuils : tous dans [0, %d] (dernier seuil %.0f)" % [int(TycoonGame.MAX_REPUTATION), max_threshold])
	var monotonic := true
	var prev := -1.0
	for lvl in c.c.shop_levels:
		if float(lvl.rep) <= prev:
			monotonic = false
		prev = float(lvl.rep)
	prev = -1.0
	for seg in c.c.segments:
		if float(seg.rep) <= prev:
			monotonic = false
		prev = float(seg.rep)
	prev = -1.0
	for ct in c.c.contracts:
		if float(ct.rep_req) <= prev:
			monotonic = false
		prev = float(ct.rep_req)
	check(monotonic, "seuils : boutique, segments et contrats croissants")
	c.delete_save_files()
	c.free()

	var cap := TycoonGame.new()
	cap.setup(508)
	cap.start_fresh(false)
	cap._add_rep_no_notify(100000.0)
	check(is_equal_approx(cap.reputation, TycoonGame.MAX_REPUTATION), "réputation : plafonnée à %d après gain énorme (%.1f)" % [int(TycoonGame.MAX_REPUTATION), cap.reputation])
	check(TestHelpers.add_full_reputation(cap) and is_equal_approx(cap.reputation, TycoonGame.MAX_REPUTATION), "réputation : outil de test au plafond")
	check(is_equal_approx(cap.effective_spawn_interval(), TycoonGame.MIN_SPAWN_INTERVAL), "demande : cadence au minimum au plafond de réputation")
	check(is_equal_approx(cap.effective_min_arrival_gap(), TycoonGame.MIN_ARRIVAL_GAP), "demande : délai minimal au plancher au plafond de réputation")
	cap.reputation = 9999.0
	cap.save_game()
	var loaded := TycoonGame.new()
	loaded.setup(509)
	check(loaded.load_game() and is_equal_approx(loaded.reputation, TycoonGame.MAX_REPUTATION), "réputation : sauvegarde supérieure au plafond ramenée à %d" % int(TycoonGame.MAX_REPUTATION))
	loaded.delete_save_files()
	loaded.free()
	cap._add_rep_no_notify(-100000.0)
	check(is_equal_approx(cap.reputation, 0.0), "réputation : plancher à 0")
	cap.delete_save_files()
	cap.free()

	# Ancien client sauvegardé : budget et multiplicateurs ramenés aux plafonds.
	var old := TycoonGame.new()
	old.setup(512)
	old.start_fresh(false)
	var dev_old: Dictionary = old.c.devices[0]
	var old_cust := _make_test_customer("cust_old_seg", str(dev_old.id))
	old_cust.segment_id = "segment_admin"
	old_cust.budget = 5.0
	old_cust.rep_mult = 3.0
	old.customers.append(old_cust)
	old.save_game()
	var old_data: Dictionary = old._read_save_file(TycoonGame.save_path)
	for item in old_data.get("customers", []):
		item["budget"] = 5.0
		item["rep_mult"] = 3.0
	var old_fw := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	old_fw.store_string(JSON.stringify(old_data))
	old_fw.close()
	var old_loaded := TycoonGame.new()
	old_loaded.setup(513)
	var old_loaded_ok := old_loaded.load_game()
	var old_cust_ok := false
	if old_loaded_ok and old_loaded.customers.size() == 1:
		var cust_ld: Dictionary = old_loaded.customers[0]
		old_cust_ok = str(cust_ld.segment_id) == "segment_business" and float(cust_ld.budget) <= TycoonGame.MAX_SEGMENT_BUDGET and float(cust_ld.rep_mult) <= TycoonGame.MAX_SEGMENT_REP_MULT
	check(old_loaded_ok and old_cust_ok, "segments : ancien client (segment_admin, budget ×5, rép. ×3) migré vers Entreprises et borné")
	old.delete_save_files()
	old.free()
	old_loaded.free()

	# Progression complète : 5 boutiques, pièces, caisses, formations et outils.
	var full := TycoonGame.new()
	full.setup(510)
	full.start_fresh(false)
	TestHelpers.add_full_money(full)
	TestHelpers.add_full_reputation(full)
	for i in 4:
		full.upgrade_shop()
	check(full.shop_level_index == 4, "progression : les 4 améliorations de boutique mènent au Siège Social (5 paliers)")
	check(not full.upgrade_shop(), "progression : boutique au niveau maximum refusée")
	for t in full.c.trainings:
		full.complete_training(str(t.id))
	for d in full.c.tools:
		full.purchase_tool(str(d.id))
	check(full.completed_trainings.size() == 4 and full.purchased_ids.keys().filter(func(k): return str(k).begins_with("tool_")).size() == 6, "progression : 4 formations et 6 outils achetés")
	full.xp = TycoonGame.XP_FOR_MAX_LEVEL
	full.level = full.level_from_xp(full.xp)
	check(full.level == TycoonGame.PLAYER_LEVEL_MAX, "progression : XP maximale = niveau joueur %d" % full.level)
	var unlocked_rooms_count := 0
	for pass_i in 12:
		TestHelpers.add_full_money(full)
		TestHelpers.add_full_reputation(full)
		for room in full.c.rooms:
			var rid := str(room.id)
			if not full.unlocked_rooms.has(rid):
				if full.unlock_room(rid):
					unlocked_rooms_count += 1
			if full.unlocked_rooms.has(rid):
				while full.can_purchase_room_item(rid):
					full.purchase_room_item(rid)
	check(unlocked_rooms_count == full.c.rooms.size() - 1, "progression : les %d pièces se débloquent avec argent, réputation, niveau et équipements requis" % (full.c.rooms.size() - 1))
	var started_contracts := 0
	for ct in full.c.contracts:
		if full.start_contract(str(ct.id)):
			started_contracts += 1
	check(started_contracts == full.c.contracts.size() and full.contracts_active.size() == full.c.contracts.size(), "contrats : les %d missions uniques démarrent avec les prérequis complets" % full.c.contracts.size())
	full.delete_save_files()
	full.free()
	p.free()
	g.free()

func _test_demand_cadence_and_bench_gain() -> void:
	print("[1d] Demande : cadence, téléphone, grades et 3 paliers d'établis")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(606)
	g.start_fresh(false)
	var gap_start := g.effective_min_arrival_gap()
	var interval_start := g.effective_spawn_interval()
	check(gap_start <= TycoonGame.BASE_ARRIVAL_GAP and gap_start >= TycoonGame.MIN_ARRIVAL_GAP, "cadence : délai minimal de départ %.2f s (borne %.1f..%.1f)" % [gap_start, TycoonGame.MIN_ARRIVAL_GAP, TycoonGame.BASE_ARRIVAL_GAP])
	g.reputation = TycoonGame.MAX_REPUTATION * 0.5
	var gap_mid_rep := g.effective_min_arrival_gap()
	var interval_mid_rep := g.effective_spawn_interval()
	check(gap_mid_rep < gap_start and interval_mid_rep < interval_start, "cadence : réputation à mi-plafond → délai %.2f s et intervalle %.2f s" % [gap_mid_rep, interval_mid_rep])
	g.reputation = 10.0
	g.shop_level_index = 2
	var gap_mid_shop := g.effective_min_arrival_gap()
	var interval_mid_shop := g.effective_spawn_interval()
	check(is_equal_approx(gap_mid_shop, gap_mid_rep) and is_equal_approx(interval_mid_shop, interval_mid_rep), "cadence : niveau de boutique à mi-échelle → même délai %.2f s et intervalle %.2f s" % [gap_mid_shop, interval_mid_shop])
	g.shop_level_index = g.c.shop_levels.size() - 1
	g.reputation = TycoonGame.MAX_REPUTATION
	check(is_equal_approx(g.effective_min_arrival_gap(), TycoonGame.MIN_ARRIVAL_GAP) and is_equal_approx(g.effective_spawn_interval(), TycoonGame.MIN_SPAWN_INTERVAL), "cadence : plafond réputation + boutique → délai %.1f s et intervalle %.1f s" % [g.effective_min_arrival_gap(), g.effective_spawn_interval()])
	g.delete_save_files()
	g.free()

	var full := TycoonGame.new()
	full.setup(607)
	full.start_fresh(false)
	TestHelpers.add_full_money(full)
	TestHelpers.add_full_reputation(full)
	for i in range(4):
		full.upgrade_shop()
	full.upgrade_cash_desk()
	var hired_all := true
	for i in range(4):
		hired_all = full.hire_cashier("cashier_host") and hired_all
	check(hired_all and full.hired_cashier_count() == 4, "cadence : 4 hôtes d'accueil embauchés (siège + caisse Pro)")
	var cash_ids: Array = []
	for emp in full.cashier_employees():
		cash_ids.append(str(emp.id))
	var promo_ok := full.promote_cashier("cashier_receptionist", str(cash_ids[0]))
	check(promo_ok and is_equal_approx(full.phone_bonus(), 0.15), "cadence : bonus téléphone du Réceptionniste / Caisse Pro (%.2f)" % full.phone_bonus())
	var base_cap_interval := full.current_spawn_interval()
	var expected_base := maxf(full.effective_min_arrival_gap(), full.effective_spawn_interval() / (1.0 + 4 * 0.15 + 0.15))
	check(is_equal_approx(base_cap_interval, expected_base) and base_cap_interval < TycoonGame.BASE_SPAWN_INTERVAL, "cadence : bonus d'accueil appliqués (%.2f s)" % base_cap_interval)
	check(full.phone_call_interval() < 30.0 and full.phone_call_interval() >= TycoonGame.MIN_PHONE_INTERVAL, "téléphone : cadence accélérée par accueil et bonus (%.2f s, plancher %.1f s)" % [full.phone_call_interval(), TycoonGame.MIN_PHONE_INTERVAL])
	full.customers.clear()
	full.customer_counter = 0
	full.spawn_timer = 0.0
	full.arrival_cooldown = 0.0
	var spawn_times: Array = []
	var prev_count := 0
	for step in range(100):
		full._tick_spawn(0.1)
		if full.customer_counter > prev_count:
			spawn_times.append((step + 1) * 0.1)
			prev_count = full.customer_counter
			full.customers.clear()
	var spawn_gap := 0.0
	if spawn_times.size() >= 2:
		spawn_gap = float(spawn_times[1]) - float(spawn_times[0])
	check(spawn_times.size() >= 2 and spawn_gap >= TycoonGame.MIN_ARRIVAL_GAP - 0.001 and spawn_gap < 5.0, "cadence : _tick_spawn enchaîne %d arrivées, écart %.2f s" % [spawn_times.size(), spawn_gap])
	full.delete_save_files()
	full.free()

	var p := TycoonGame.new()
	p.setup(608)
	p.start_fresh(false)
	var capg := TycoonGame.new()
	capg.setup(611)
	capg.start_fresh(false)
	TestHelpers.add_full_reputation(capg)
	# Assez de techniciens pour vérifier la limite des places physiques à part.
	TestHelpers.add_full_money(capg)
	capg.shop_level_index = capg.c.shop_levels.size() - 1
	for room in capg.c.rooms:
		capg.unlocked_rooms[room.id] = true
	for slot in capg.c.bench_slots:
		capg.purchase_workbench()
		capg.hire_technician("tech_apprentice")
	check(capg.staffed_bench_count() * 2 >= capg.active_seats() + TycoonGame.QUEUE_SPOTS, "cadence : capacité de traitement suffisante pour remplir la file")
	var dev_cap: Dictionary = capg.c.devices[0]
	var seats_cap := capg.active_seats()
	for i in range(seats_cap):
		var cc := _make_test_customer("full_seat_%d" % i, str(dev_cap.id))
		cc.place = {"kind": "seat", "index": i}
		capg.customers.append(cc)
	for i in range(TycoonGame.QUEUE_SPOTS):
		var cq := _make_test_customer("full_queue_%d" % i, str(dev_cap.id))
		cq.place = {"kind": "queue", "index": i}
		capg.customers.append(cq)
	capg.spawn_timer = 0.5
	var before_full := capg.customer_counter
	capg._tick_spawn(0.6)
	check(capg.customer_counter == before_full and is_equal_approx(capg.spawn_timer, 0.5), "cadence : minuteur gelé quand la capacité est pleine (aucun client perdu)")
	capg.customers.pop_back()
	capg._tick_spawn(0.6)
	check(capg.customer_counter == before_full + 1, "cadence : arrivage servi dès qu'une place se libère")
	capg.delete_save_files()
	capg.free()

	var phone_ok := p.hire_cashier("cashier_host")
	p.money = 1000.0
	var starter_interval := p.phone_call_interval()
	var p_cash := str(p.cashier_employees()[0].id)
	phone_ok = p.promote_cashier("cashier_receptionist", p_cash) and phone_ok
	check(phone_ok and p.phone_call_interval() < starter_interval and is_equal_approx(starter_interval, 37.5), "téléphone : un Hôte promu Réceptionniste accélère les appels (%.2f → %.2f s)" % [starter_interval, p.phone_call_interval()])
	check(is_equal_approx(p.phone_call_interval(), 45.0 / (1.2 * 1.15)), "téléphone : bonus Réceptionniste ×1,15 appliqué aux appels (%.2f s)" % p.phone_call_interval())
	p.customers.clear()
	p.arrival_cooldown = 0.0
	p.phone_timer = 0.0
	p._tick_phone(0.1)
	check(p.customers.size() == 1 and is_equal_approx(p.arrival_cooldown, 0.0), "téléphone : un appel ajoute un client sans poser de délai d'arrivée")
	check(is_equal_approx(p.phone_timer, p.phone_call_interval()), "téléphone : minuteur réarmé à %.2f s" % p.phone_call_interval())
	check(p.try_spawn_customer() and p.customer_counter == 2 and p.customers.size() == 2, "téléphone : arrivée normale toujours possible juste après (client additif)")
	p.customers.clear()
	p.customer_counter = 0
	p.arrival_cooldown = 1.5
	p.phone_timer = 0.0
	p._tick_phone(0.1)
	check(p.customers.size() == 1 and is_equal_approx(p.arrival_cooldown, 1.5), "téléphone : appel servi pendant un délai d'arrivée normal (délai inchangé)")
	p.customers.clear()
	p.arrival_cooldown = 0.0
	p.intakes.append({"customer_id": "cust_busy", "employee_id": p_cash, "remaining": 3.0, "total": 6.0})
	p.phone_timer = 0.0
	p._tick_phone(0.1)
	check(p.customers.is_empty() and is_equal_approx(p.phone_timer, 0.0), "téléphone : appel mis en attente si aucun caissier libre (non perdu)")
	p.intakes.clear()
	p._tick_phone(0.1)
	check(p.customers.size() == 1 and is_equal_approx(p.phone_timer, p.phone_call_interval()), "téléphone : appel servi dès qu'un caissier se libère")
	p.delete_save_files()
	p.free()

	var sim := TycoonGame.new()
	sim.setup(609)
	sim.start_fresh(false)
	var sim_ok := sim.hire_cashier("cashier_host")
	sim.phone_timer = 0.0
	sim.spawn_timer = 3.0
	var t := 0.0
	while t < 3.1:
		sim.tick(0.1)
		t += 0.1
	check(sim_ok and sim.customer_counter >= 2, "cadence : appel téléphonique + arrivée normale = %d clients en %.1f s" % [sim.customer_counter, t])
	sim.delete_save_files()
	sim.free()

	# Établis : 3 paliers, vitesse et qualité nettement lisibles.
	var b := TycoonGame.new()
	b.setup(610)
	b.start_fresh(false)
	var basic_tier: Dictionary = b.c.bench_tiers[0]
	var top_tier: Dictionary = b.c.bench_tiers[b.c.bench_tiers.size() - 1]
	check(b.c.bench_tiers.size() == 3, "établis : 3 paliers d'amélioration")
	check(is_equal_approx(b.repair_speed_multiplier("bench_1"), 1.0) and is_equal_approx(b.repair_quality_modifier("bench_1"), 1.0), "établis : facteurs de base ×1,00 sans bonus")
	for tr in b.c.trainings:
		b.completed_trainings[str(tr.id)] = true
	for item in b.c.tools:
		b.purchased_ids[str(item.id)] = true
	var speed_basic := b.repair_speed_multiplier("bench_1")
	var quality_basic := b.repair_quality_modifier("bench_1")
	b.bench_levels["bench_1"] = b.c.bench_tiers.size() - 1
	var speed_top := b.repair_speed_multiplier("bench_1")
	var quality_top := b.repair_quality_modifier("bench_1")
	check(is_equal_approx(speed_top / speed_basic, float(top_tier.speed) / float(basic_tier.speed)) and speed_top / speed_basic >= 1.3, "établis : palier de vitesse entier sous les bonus globaux (×%.2f → ×%.2f, rapport ×%.2f)" % [speed_basic, speed_top, speed_top / speed_basic])
	check(is_equal_approx(quality_basic, 1.0 + b.global_quality_bonus()) and b.global_quality_bonus() < TycoonGame.MAX_GLOBAL_QUALITY_BONUS and b.quality_factor(quality_top) > b.quality_factor(quality_basic), "établis : palier de qualité encore utile sous les bonus globaux (facteur %.2f → %.2f)" % [b.quality_factor(quality_basic), b.quality_factor(quality_top)])
	check(b.global_quality_bonus(5.0) > b.global_quality_bonus(4.0) and b.global_quality_bonus(1000.0) <= TycoonGame.MAX_GLOBAL_QUALITY_BONUS + 0.0001, "qualité globale : apport croissant sans pallier nul (%.4f → %.4f, borne %.2f)" % [b.global_quality_bonus(4.0), b.global_quality_bonus(5.0), TycoonGame.MAX_GLOBAL_QUALITY_BONUS])
	b.delete_save_files()
	b.free()

	var rb := TycoonGame.new()
	rb.setup(612)
	rb.start_fresh(false)
	var dev_rb: Dictionary = rb.c.devices[0]
	rb.bench_jobs["bench_1"] = {"job_id": "t_basic", "customer_id": "cust_t", "device_id": str(dev_rb.id), "base_time": 100.0, "remaining": 100.0, "price": 10.0, "quoted": 10.0}
	rb._tick_benches(10.0)
	var rem_basic := float(rb.bench_jobs["bench_1"].remaining)
	rb.bench_levels["bench_1"] = rb.c.bench_tiers.size() - 1
	rb.bench_jobs["bench_1"] = {"job_id": "t_top", "customer_id": "cust_t", "device_id": str(dev_rb.id), "base_time": 100.0, "remaining": 100.0, "price": 10.0, "quoted": 10.0}
	rb._tick_benches(10.0)
	var rem_top := float(rb.bench_jobs["bench_1"].remaining)
	check(rem_top < rem_basic and is_equal_approx((100.0 - rem_top) / (100.0 - rem_basic), float(top_tier.speed) / float(basic_tier.speed)), "établis : réparation réelle accélérée par le palier (%.1f s retirées au lieu de %.1f s sur 10 s simulées)" % [100.0 - rem_top, 100.0 - rem_basic])
	rb.delete_save_files()
	rb.free()

	var run_one := _simulate_bench_gain(false, 8)
	var run_two := _simulate_bench_gain(true, 8)
	var t_one := float(run_one.elapsed)
	var t_two := float(run_two.elapsed)
	check(int(run_one.served) == 8 and int(run_two.served) == 8 and int(run_one.staffed) == 1 and int(run_two.staffed) == 2, "établi supplémentaire : 8 clients servis avec 1 puis 2 établis actifs (même opérateur apprenti)")
	check(t_two < t_one * 0.80, "établi supplémentaire : 8 clients servis en %.1f s avec 2 établis au lieu de %.1f s avec 1 (gain %.0f %%)" % [t_two, t_one, (1.0 - t_two / maxf(0.1, t_one)) * 100.0])

func _make_test_customer(id: String, device_id: String) -> Dictionary:
	return {"id": id, "name": id, "arrived": true, "is_in_intake": false, "intake_complete": false, "checkout_pending": false, "checkout_ready": false, "checkout_timer": 0.0, "arrival_timer": 0.0, "device_ids": [device_id], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0, "budget": 1.0, "rep_mult": 1.0, "patience_mult": 1.0, "place": {"kind": "queue", "index": 0}, "segment_id": "segment_individuals"}

func _simulate_bench_gain(extra_bench: bool, customer_count: int) -> Dictionary:
	var g := TycoonGame.new()
	g.setup(620 if extra_bench else 619)
	g.start_fresh(false)
	TestHelpers.add_full_money(g)
	TestHelpers.add_full_reputation(g)
	g.upgrade_shop()
	g.purchase_workbench()
	g.hire_technician("tech_apprentice")
	g.hire_technician("tech_apprentice")
	if not extra_bench:
		g.bench_levels.erase("bench_2")
		g.bench_jobs.erase("bench_2")
		g.bench_completed.erase("bench_2")
		g.bench_staff.erase("bench_2")
	var dev: Dictionary = g.c.devices[0]
	var seats := g.active_seats()
	for i in range(customer_count):
		var cust := _make_test_customer("sim_cust_%d" % i, str(dev.id))
		cust.intake_complete = true
		cust.arrived = true
		cust.patience = 9999.0
		cust.max_patience = 9999.0
		if i < seats:
			cust.place = {"kind": "seat", "index": i}
		else:
			cust.place = {"kind": "queue", "index": i - seats}
		g.customers.append(cust)
	g.spawn_timer = 1000000.0
	g.phone_timer = 1000000.0
	var elapsed := 0.0
	while elapsed < 600.0 and g.clients_served < customer_count:
		g.tick(0.1)
		elapsed += 0.1
	var result := {"elapsed": elapsed, "served": g.clients_served, "staffed": g.staffed_bench_count()}
	g.delete_save_files()
	g.free()
	return result

func _test_save_load() -> void:
	print("[2] Sauvegarde / chargement / migration v3")
	var save_path := TycoonGame.save_path
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(101)
	g.start_fresh(false)
	g.money = 4321.5
	g.reputation = 42.25
	g.xp = 260
	g.level = g.level_from_xp(g.xp)
	g.repairs_completed = 17
	g.clients_served = 19
	g.set_time_of_day("dusk")
	g.weather = TycoonGame.WEATHER_FOG
	g.purchased_ids["tool_screwdriver"] = true
	g.completed_trainings["training_android"] = true
	g.purchased_ids["training_android"] = true
	g.unlocked_rooms["storage"] = true
	g.room_items["reception"]["reception_counter"] = true
	g.bench_levels["bench_2"] = 1
	g.bench_staff["bench_2"] = ""
	g.bench_jobs["bench_2"] = null
	g.bench_completed["bench_2"] = null
	g.contracts_active["contract_start"] = {"remaining": 321.0, "progress": 7}
	g.contracts_completed["contract_tablets"] = true
	check(g.save_game(), "sauvegarde écrite")
	check(FileAccess.file_exists(save_path), "fichier de sauvegarde présent")
	check(g.save_game(), "deuxième sauvegarde (.bak créé)")
	check(FileAccess.file_exists(save_path + ".bak"), "fichier .bak présent")
	var raw_saved: Dictionary = g._read_save_file(save_path)
	check(int(raw_saved.get("save_version", 0)) == TycoonGame.SAVE_VERSION, "sauvegarde au format v%d" % TycoonGame.SAVE_VERSION)
	for removed_key in ["express_auto", "express_slots", "local_missions", "renovation_plan", "repair_pass", "parts_policy", "quality_controls", "room_item_levels", "pass_points", "boost_until"]:
		if raw_saved.has(removed_key):
			check(false, "ancien champ encore sauvegardé : %s" % removed_key)
	check(not raw_saved.has("express_auto") and not raw_saved.has("room_item_levels") and not raw_saved.has("local_missions"), "sauvegarde v3 sans les systèmes supprimés")
	check(str(raw_saved.get("weather", "")) == TycoonGame.WEATHER_FOG and not raw_saved.has("weather_mask"), "sauvegarde : météo unique enregistrée sans l'ancien masque cumulable")
	var g2 := TycoonGame.new()
	g2.setup(999)
	check(g2.load_game(), "chargement réussi")
	check(g2.get_migration_backups().is_empty(), "chargement v3 : aucune copie de migration créée")
	check(absf(g2.money - 4321.5) < 0.01, "argent restauré")
	check(absf(g2.reputation - 42.25) < 0.01, "réputation restaurée")
	check(g2.xp == 260 and g2.level == 3, "XP restaurée et niveau recalculé depuis l'XP (%d / %d)" % [g2.xp, g2.level])
	check(g2.repairs_completed == 17 and g2.clients_served == 19, "statistiques restaurées")
	check(g2.time_of_day == "dusk" and g2.weather == TycoonGame.WEATHER_FOG, "heure et météo restaurées")
	check(g2.completed_trainings.has("training_android") and g2.purchased_ids.has("tool_screwdriver"), "achats / formations restaurés")
	check(g2.unlocked_rooms.has("reception") and not g2.unlocked_rooms.has("main_workshop") and g2.unlocked_rooms.has("storage") and g2.room_items.get("reception", {}).has("reception_counter"), "pièces et équipements restaurés (Accueil de base, Atelier verrouillé)")
	check(g2.bench_levels.has("bench_2") and int(g2.bench_levels["bench_2"]) == 1, "établi 2 palier 1 restauré")
	check(g2.contracts_active.has("contract_start") and int(g2.contracts_active["contract_start"].progress) == 7, "contrat actif restauré")
	check(g2.contracts_completed.has("contract_tablets") and not g2.contracts_active.has("contract_tablets"), "contrat terminé non rechargé comme actif")
	check(str(g2.bench_staff.get("bench_1", "")) == TycoonGame.FREE_AGENT, "gérant gratuit réassigné sans technicien")
	# Une sauvegarde supplémentaire met à jour le .bak avec l'état précédent.
	g.money = 5555.5
	check(g.save_game(), "troisième sauvegarde (.bak mis à jour)")
	var g_bak := TycoonGame.new()
	g_bak.setup(5)
	check(absf(float(g_bak._read_save_file(save_path + ".bak").get("money", 0.0)) - 4321.5) < 0.01, ".bak contient l'état précédent")
	g_bak.free()
	# Sauvegarde corrompue : repli sur .bak, original conservé et écriture verrouillée avant accord.
	var corrupt_text := "{ ceci n'est pas du JSON"
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	f.store_string(corrupt_text)
	f.close()
	var corrupt_bytes := FileAccess.get_file_as_bytes(save_path)
	var g3 := TycoonGame.new()
	g3.setup(5)
	check(g3.load_game(), "sauvegarde corrompue : repli sur .bak")
	check(g3.save_recovery_mode() == "backup" and g3._save_locked_for_unreadable_save, "sauvegarde corrompue : écriture verrouillée en attente d'accord")
	var preserved_corrupt := g3._unreadable_save_copy_path
	check(preserved_corrupt != "" and FileAccess.file_exists(preserved_corrupt) and FileAccess.get_file_as_bytes(preserved_corrupt) == corrupt_bytes, "sauvegarde corrompue : copie exacte de l'original conservée")
	check(absf(g3.money - 4321.5) < 0.01, "état restauré depuis .bak")
	var before_money := g3.money
	var before_repairs := g3.repairs_completed
	check(not g3.save_game() and FileAccess.get_file_as_bytes(save_path) == corrupt_bytes, "sauvegarde corrompue : original jamais écrasé avant accord explicite")
	var offline_ok := g3.apply_offline_progress(Time.get_unix_time_from_system() - 3600.0)
	check(offline_ok and g3.repairs_completed > before_repairs and g3.money > before_money, "progression hors ligne appliquée (+%d réparations)" % (g3.repairs_completed - before_repairs))
	check(g3.last_offline_summary.has("money") and int(g3.last_offline_summary.get("xp", 0)) > 0 and not g3.last_offline_summary.has("pass_points"), "résumé hors ligne simplifié (argent, réputation, XP)")
	check(g3.accept_save_recovery() and not g3._save_locked_for_unreadable_save and g3.save_recovery_mode() == "", "sauvegarde corrompue : copie de secours acceptée explicitement")
	check(FileAccess.file_exists(preserved_corrupt) and FileAccess.get_file_as_bytes(preserved_corrupt) == corrupt_bytes, "sauvegarde corrompue : copie de l'original toujours présente après réécriture")
	check(int(g3._read_save_file(save_path).get("save_version", 0)) == TycoonGame.SAVE_VERSION, "sauvegarde corrompue : copie de secours réécrite en v%d" % TycoonGame.SAVE_VERSION)
	var g4 := TycoonGame.new()
	g4.setup(6)
	check(g4.load_game() and absf(g4.money - g3.money) < 0.01, "sauvegarde saine après repli sur .bak")
	check(not g4._read_save_file(save_path + ".bak").is_empty(), "fichier .bak préservé après repli")
	# Valeur imbriquée mal typée : repli sur .bak.
	var f_nested := FileAccess.open(save_path, FileAccess.WRITE)
	f_nested.store_string("{\"godot_port\": true, \"save_version\": 3, \"money\": 10, \"reputation\": 10, \"shop_level_index\": 0, \"cash_desk_level\": 0, \"purchased_ids\": [], \"completed_trainings\": [], \"unlocked_rooms\": [], \"employees\": [], \"customers\": [], \"contracts_completed\": [], \"room_items\": {\"main_workshop\": \"oups\"}, \"bench_levels\": {}, \"bench_staff\": {}, \"bench_jobs\": {}, \"bench_completed\": {}, \"contracts_active\": {}, \"ops\": {}}")
	f_nested.close()
	var g8 := TycoonGame.new()
	g8.setup(10)
	check(g8.load_game() and absf(g8.money - 4321.5) < 0.01, "sauvegarde imbriquée mal typée : repli sur .bak")
	g8.free()
	# Repli sur .tmp quand le principal et le .bak manquent, et ménage des fichiers temporaires.
	var g6 := TycoonGame.new()
	g6.setup(8)
	g6.start_fresh(false)
	g6.money = 7777.5
	check(g6.save_game(), "sauvegarde témoin pour .tmp")
	var tmp_text := FileAccess.get_file_as_string(save_path)
	g6.delete_save_files()
	var ftmp := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	ftmp.store_string(tmp_text)
	ftmp.close()
	var g7 := TycoonGame.new()
	g7.setup(9)
	check(g7.load_game() and absf(g7.money - 7777.5) < 0.01, "sauvegarde .tmp : repli sur .tmp")
	for junk_name in [".bak.tmp", ".restore.tmp", ".restore.old", ".bak.restore.tmp", ".migration-v2-2000-01-01T00-00-00.bak.tmp"]:
		var fj := FileAccess.open(save_path + junk_name, FileAccess.WRITE)
		fj.store_string("x")
		fj.close()
	g7.delete_save_files()
	var clean_ok := not FileAccess.file_exists(save_path) and not FileAccess.file_exists(save_path + ".tmp")
	for junk_name in [".bak.tmp", ".restore.tmp", ".restore.old", ".bak.restore.tmp", ".migration-v2-2000-01-01T00-00-00.bak.tmp"]:
		clean_ok = clean_ok and not FileAccess.file_exists(save_path + junk_name)
	check(clean_ok, "ménage .tmp, .bak.tmp, restauration et copies temporaires")

	# Migration v2 → v3 : anciens rôles, segments, achats, paliers et champs supprimés.
	var legacy := {
		"godot_port": true, "save_version": 2, "saved_at": Time.get_unix_time_from_system(),
		"money": 5000.0, "reputation": 150.0, "level": 9, "xp": 9999,
		"workshops_count": 2, "employees_count": 2, "clients_served": 30, "repairs_completed": 31,
		"shop_level_index": 6, "cash_desk_level": 2,
		"purchased_ids": ["training_apple", "tool_thermal", "machine_robot", "research_ai_diagnostics", "research_console_architecture", "research_data_recovery", "tool_unknown"],
		"completed_trainings": ["training_android", "training_apple"],
		"unlocked_rooms": ["main_workshop", "reception", "storage", "unknown_room"],
		"room_items": {"main_workshop": ["workbench", "chair"], "storage": ["storage_shelves"], "inconnue": ["x"]},
		"room_item_levels": {"main_workshop": {"chair": 3}},
		"bench_levels": {"bench_1": 4, "bench_2": 1, "bench_99": 2},
		"bench_staff": {"bench_1": "tech_intern", "bench_2": "cashier_starter"},
		"bench_jobs": {}, "bench_completed": {},
		"employees": [
			{"id": "tech_old_1", "role_id": "tech_intern", "role_type": "technician", "level": 6, "speed": 9.0, "quality": 9.0, "daily_wage": 999.0},
			{"id": "cash_old_1", "role_id": "cashier_starter", "role_type": "cashier", "level": 4, "speed": 9.0, "quality": 9.0, "daily_wage": 999.0},
		],
		"customers": [
			{"id": "cust_1", "name": "Ancien client", "arrived": true, "segment_id": "segment_hospitals", "budget": 5.0, "patience_mult": 0.0, "rep_mult": 3.0, "max_patience": 60.0, "patience": 40.0, "device_ids": ["PhoneScreen"], "place": {"kind": "queue", "index": 0}, "need_id": "need_old"}
		],
		"contracts_active": {"contract_start": {"remaining": 120.0, "progress": 99}, "contrat_supprime": {"remaining": 5.0, "progress": 1}},
		"contracts_completed": ["contract_tablets", "contrat_supprime"],
		"daily_last_day": -1, "daily_streak": 0,
		"time_of_day": "dusk", "weather_mask": 2,
		"express_auto": true, "express_slots": [{"active": true}],
		"local_missions": {"current": "x"}, "renovation_plan": {"done": true},
		"repair_pass": {"points": 99}, "parts_policy": "cheap", "quality_controls": {"enabled": true},
		"ops": {"satisfaction": 0.7, "pending_warranty": 0}
	}
	g7.delete_save_files()
	var f_legacy := FileAccess.open(save_path, FileAccess.WRITE)
	f_legacy.store_string(JSON.stringify(legacy))
	f_legacy.close()
	var legacy_bytes := FileAccess.get_file_as_bytes(save_path)
	var mig := TycoonGame.new()
	mig.setup(77)
	check(mig.load_game(), "migration : ancienne sauvegarde v2 chargée")
	check(mig._loaded_with_changes, "migration : sauvegarde marquée à réécrire")
	var mig_backups := mig.get_migration_backups()
	check(mig_backups.size() == 1 and str(mig_backups[0]).get_file().begins_with("savegame_test.json.migration-v2-") and str(mig_backups[0]).get_file().ends_with(".bak"), "migration : copie horodatée v2 créée avant conversion")
	check(not mig_backups.is_empty() and FileAccess.get_file_as_bytes(str(mig_backups[0])) == legacy_bytes and FileAccess.get_file_as_bytes(save_path) == legacy_bytes, "migration : copie horodatée exacte avant réécriture")
	# La conversion en mémoire n'a pas encore touché le fichier d'origine.
	check(FileAccess.get_file_as_bytes(save_path) == legacy_bytes, "migration : fichier d'origine intact avant réécriture")
	var extra_copy := mig._create_migration_backup(save_path, 2)
	check(extra_copy != "" and mig.get_migration_backups().size() == 2 and extra_copy != str(mig_backups[0]), "migration : copies uniques malgré collision dans la même seconde")
	check(mig.xp == TycoonGame.XP_FOR_MAX_LEVEL and mig.level == TycoonGame.PLAYER_LEVEL_MAX, "migration : XP plafonnée à %d et niveau %d" % [TycoonGame.XP_FOR_MAX_LEVEL, TycoonGame.PLAYER_LEVEL_MAX])
	check(mig.shop_level_index == 4 and mig.cash_desk_level == 1, "migration : boutique et caisse ramenées aux nouveaux paliers (%d / %d)" % [mig.shop_level_index, mig.cash_desk_level])
	check(mig.bench_levels.get("bench_1", -1) == 2 and not mig.bench_levels.has("bench_99"), "migration : paliers d'établi ramenés aux 3 paliers actuels")
	check(mig.employees.size() == 2 and str(mig.employees[0].role_id) == "tech_apprentice" and str(mig.employees[1].role_id) == "cashier_host", "migration : employés ramenés aux grades fixes")
	check(is_equal_approx(float(mig.employees[0].daily_wage), 18.0) and is_equal_approx(float(mig.employees[0].speed), 0.80) and not mig.employees[0].has("level") and not mig.employees[0].has("spec"), "migration : statistiques d'employé recalculées depuis le grade, sans niveau ni spécialité")
	check(mig.completed_trainings.has("training_android") and mig.completed_trainings.has("training_tablette") and mig.purchased_ids.has("training_tablette"), "migration : anciennes formations converties (training_apple → training_tablette)")
	check(mig.completed_trainings.has("training_console") and mig.completed_trainings.has("training_pc") and mig.purchased_ids.has("training_console") and mig.purchased_ids.has("training_pc"), "migration : anciennes recherches converties en formations débloquées")
	check(mig.is_category_unlocked("Console") and mig.is_category_unlocked("PC"), "migration : catégories Console et PC débloquées par les formations migrées")
	check(mig.purchased_ids.has("tool_soldering") and mig.purchased_ids.has("tool_microscope") and mig.purchased_ids.has("tool_micro_lab"), "migration : anciens outils/machines/recherches fusionnés en outils")
	check(not mig.purchased_ids.has("tool_unknown"), "migration : identifiant d'achat inconnu ignoré")
	check(mig.unlocked_rooms.has("reception") and mig.unlocked_rooms.has("storage") and not mig.unlocked_rooms.has("unknown_room"), "migration : pièces inconnues ignorées")
	check(mig.weather == GameContent.WEATHER_FOG, "migration : ancien masque météo (brouillard) converti en météo unique")
	check(mig.is_room_item_purchased("main_workshop", "chair") and not mig.is_room_item_purchased("main_workshop", "plant"), "migration : module installé conservé (achat unique)")
	check(mig.customers.size() == 1 and str(mig.customers[0].segment_id) == "segment_business" and not mig.customers[0].has("need_id"), "migration : client ramené à un profil valide et sans besoin d'accueil")
	check(float(mig.customers[0].budget) <= TycoonGame.MAX_SEGMENT_BUDGET + 0.001 and float(mig.customers[0].rep_mult) <= TycoonGame.MAX_SEGMENT_REP_MULT + 0.001 and float(mig.customers[0].patience_mult) >= 0.1, "migration : statistiques client bornées")
	check(mig.contracts_completed.has("contract_tablets") and not mig.contracts_completed.has("contrat_supprime"), "migration : contrats inconnus ignorés")
	check(not mig.contracts_active.has("contrat_supprime") and int(mig.contracts_active.get("contract_start", {}).get("progress", -1)) == 10, "migration : contrat actif borné à sa cible")
	check(mig.save_game(), "migration : sauvegarde réécrite")
	var mig_raw: Dictionary = mig._read_save_file(save_path)
	check(int(mig_raw.get("save_version", 0)) == 3 and not mig_raw.has("room_item_levels") and not mig_raw.has("express_auto"), "migration : fichier réécrit en v3 sans anciens champs")
	var mig_backups_after := mig.get_migration_backups()
	check(mig_backups_after.size() == 2 and FileAccess.get_file_as_bytes(str(mig_backups_after[0])) == legacy_bytes and FileAccess.get_file_as_bytes(str(mig_backups_after[1])) == legacy_bytes, "migration : copies horodatées conservées après réécriture v3")
	mig.delete_save_files()
	check(mig.get_migration_backups().is_empty() and not FileAccess.file_exists(save_path), "migration : copies horodatées nettoyées avec la sauvegarde")
	mig.free()

	# Vrai format v1 : sans placed_objects ni daily_*, avec express_* et anciens compteurs ops.
	_clean_saves()
	var v1_data := _make_true_v1_data()
	check(not v1_data.has("placed_objects") and not v1_data.has("daily_last_day") and not v1_data.has("daily_streak") and v1_data.has("express_slots") and v1_data.has("express_auto"), "migration v1 : fixture au format d'origine (sans placed_objects ni daily_*, avec express_*)")
	var v1_text := JSON.stringify(v1_data, "\t")
	_write_text(save_path, v1_text)
	var v1_bytes := FileAccess.get_file_as_bytes(save_path)
	var mig_v1 := TycoonGame.new()
	mig_v1.setup(81)
	check(mig_v1.load_game(), "migration v1 : sauvegarde v1 chargée")
	check(mig_v1._loaded_with_changes and mig_v1.placed_objects.is_empty() and absf(mig_v1.money - 2750.0) < 0.01, "migration v1 : marquée à réécrire, grille vide et argent conservé (2 750 €)")
	var v1_backups := mig_v1.get_migration_backups()
	check(v1_backups.size() == 1 and str(v1_backups[0]).get_file().begins_with("savegame_test.json.migration-v1-") and FileAccess.get_file_as_bytes(str(v1_backups[0])) == v1_bytes, "migration v1 : copie horodatée v1 exacte créée avant conversion")
	check(mig_v1.employees.size() == 2 and str(mig_v1.employees[0].role_id) == "tech_technician" and str(mig_v1.employees[1].role_id) == "cashier_receptionist", "migration v1 : anciens grades (tech_junior, cashier_senior) ramenés aux grades fixes")
	check(mig_v1.completed_trainings.has("training_android") and mig_v1.completed_trainings.has("training_tablette") and mig_v1.purchased_ids.has("tool_multimeter") and not mig_v1.purchased_ids.has("training_apple"), "migration v1 : anciens achats et formations convertis")
	check(mig_v1.customers.size() == 1 and str(mig_v1.customers[0].segment_id) == "segment_gamers" and bool(mig_v1.customers[0].get("arrived", false)) and not mig_v1.customers[0].has("need_id"), "migration v1 : client conservé (Gamers), champ besoin supprimé")
	check(mig_v1.contracts_active.has("contract_start") and int(mig_v1.contracts_active.get("contract_start", {}).get("progress", -1)) == 10 and mig_v1.contracts_completed.has("contract_gamers"), "migration v1 : contrats actifs et terminés conservés")
	check(is_equal_approx(float(mig_v1.ops.satisfaction), 0.64) and int(mig_v1.ops.reviews_received) == 6 and mig_v1.ops.review_history.size() == 1 and is_equal_approx(float(mig_v1.ops.review_history[0].rating), 4.2) and int(mig_v1.ops.pending_warranty) == 1 and is_equal_approx(float(mig_v1.ops.warranty_timer), 30.0), "migration v1 : compteurs ops actuels conservés")
	check(not mig_v1.ops.has("warranty_claims") and not mig_v1.ops.has("successful_repairs") and not mig_v1.ops.has("quality_score") and not mig_v1.ops.has("active_market_event"), "migration v1 : anciens champs ops ignorés")
	check(mig_v1.flush_loaded_changes() and not mig_v1._loaded_with_changes, "migration v1 : flush_loaded_changes réussit et acquitte la réécriture")
	var v1_raw: Dictionary = mig_v1._read_save_file(save_path)
	check(int(v1_raw.get("save_version", 0)) == 3 and not v1_raw.has("express_slots") and not v1_raw.has("express_auto") and not v1_raw.has("room_item_levels") and v1_raw.get("placed_objects", null) is Array and (v1_raw.get("placed_objects", []) as Array).is_empty(), "migration v1 : fichier réécrit en v3 sans express_* ni anciens champs, placed_objects vide")
	var v1_raw_ops: Dictionary = v1_raw.get("ops", {})
	check(v1_raw_ops.size() == 5 and v1_raw_ops.has("satisfaction") and v1_raw_ops.has("review_history") and not v1_raw_ops.has("warranty_claims"), "migration v1 : ops réécrits avec les 5 compteurs actuels uniquement")
	check(mig_v1.get_migration_backups().size() == 1 and FileAccess.get_file_as_bytes(str(mig_v1.get_migration_backups()[0])) == v1_bytes, "migration v1 : copie horodatée toujours exacte après réécriture")
	mig_v1.delete_save_files()
	var v1_leftovers := 0
	var v1_dir := DirAccess.open("user://")
	if v1_dir != null:
		for fname in v1_dir.get_files():
			if fname.begins_with("savegame_test.json.migration-v1-"):
				v1_leftovers += 1
	check(mig_v1.get_migration_backups().is_empty() and v1_leftovers == 0 and not FileAccess.file_exists(save_path), "migration v1 : copies .migration-v1-*.bak nettoyées par delete_save_files")
	mig_v1.free()

	# Migration depuis un repli .bak ou .tmp : la copie horodatée porte sur le fichier réellement lu.
	_clean_saves()
	var fb_legacy := FileAccess.open(save_path + ".bak", FileAccess.WRITE)
	fb_legacy.store_buffer(legacy_bytes)
	fb_legacy.close()
	var fallback_bak := TycoonGame.new()
	fallback_bak.setup(84)
	check(fallback_bak.load_game(), "migration : repli .bak v2 chargé")
	var fb_baks := fallback_bak.get_migration_backups()
	check(fb_baks.size() == 1 and str(fb_baks[0]).get_file().begins_with("savegame_test.json.bak.migration-v2-") and FileAccess.get_file_as_bytes(str(fb_baks[0])) == legacy_bytes, "migration : copie horodatée créée pour le repli .bak")
	check(fallback_bak.save_game() and int(fallback_bak._read_save_file(save_path).get("save_version", 0)) == 3, "migration : repli .bak réécrit en v3")
	fallback_bak.delete_save_files()
	check(fallback_bak.get_migration_backups().is_empty() and not FileAccess.file_exists(save_path + ".bak") and not FileAccess.file_exists(save_path), "migration : repli .bak et copie nettoyés")
	fallback_bak.free()
	_clean_saves()
	var ft_legacy := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	ft_legacy.store_buffer(legacy_bytes)
	ft_legacy.close()
	var fallback_tmp := TycoonGame.new()
	fallback_tmp.setup(85)
	check(fallback_tmp.load_game(), "migration : repli .tmp v2 chargé")
	var ft_baks := fallback_tmp.get_migration_backups()
	check(ft_baks.size() == 1 and str(ft_baks[0]).get_file().begins_with("savegame_test.json.tmp.migration-v2-") and FileAccess.get_file_as_bytes(str(ft_baks[0])) == legacy_bytes, "migration : copie horodatée créée pour le repli .tmp")
	fallback_tmp.delete_save_files()
	check(fallback_tmp.get_migration_backups().is_empty() and not FileAccess.file_exists(save_path + ".tmp"), "migration : repli .tmp et copie nettoyés")
	fallback_tmp.free()
	# Échec de conversion depuis un repli .bak : le fichier .bak d'origine est restauré.
	_clean_saves()
	var fbak_fail := FileAccess.open(save_path + ".bak", FileAccess.WRITE)
	fbak_fail.store_buffer(legacy_bytes)
	fbak_fail.close()
	var fallback_fail := FailingConversionGame.new()
	fallback_fail.setup(86)
	check(not fallback_fail.load_game(), "migration : échec de conversion depuis .bak signalé")
	check(not FileAccess.file_exists(save_path) and FileAccess.get_file_as_bytes(save_path + ".bak") == legacy_bytes, "migration : repli .bak d'origine restauré après échec")
	fallback_fail.delete_save_files()
	check(fallback_fail.get_migration_backups().is_empty() and not FileAccess.file_exists(save_path + ".bak"), "migration : repli .bak et copies nettoyés")
	fallback_fail.free()

	# Échec de conversion : la copie horodatée restaure la sauvegarde d'origine.
	_clean_saves()
	var f_fail := FileAccess.open(save_path, FileAccess.WRITE)
	f_fail.store_buffer(legacy_bytes)
	f_fail.close()
	var fail_mig := FailingConversionGame.new()
	fail_mig.setup(78)
	check(not fail_mig.load_game(), "migration : échec de conversion signalé")
	check(FileAccess.get_file_as_bytes(save_path) == legacy_bytes, "migration : sauvegarde d'origine restaurée après échec de conversion")
	var fail_backups := fail_mig.get_migration_backups()
	check(fail_backups.size() == 1 and FileAccess.get_file_as_bytes(str(fail_backups[0])) == legacy_bytes, "migration : copie horodatée exacte conservée après échec")
	check(not fail_mig._loaded_with_changes and is_equal_approx(fail_mig.money, 750.0), "migration : état remis à neuf après échec")
	check(not FileAccess.file_exists(save_path + ".restore.tmp"), "migration : aucun fichier temporaire de restauration")
	fail_mig.delete_save_files()
	check(fail_mig.get_migration_backups().is_empty() and not FileAccess.file_exists(save_path), "migration : copies horodatées nettoyées par delete_save_files")
	fail_mig.free()

	# Copie horodatée impossible : migration annulée, original intact et protégé.
	_clean_saves()
	var f_nobak := FileAccess.open(save_path, FileAccess.WRITE)
	f_nobak.store_buffer(legacy_bytes)
	f_nobak.close()
	var no_bak := BackupFailingMigrationGame.new()
	no_bak.setup(83)
	check(not no_bak.load_game(), "migration : annulée si la copie horodatée échoue")
	check(FileAccess.get_file_as_bytes(save_path) == legacy_bytes and not no_bak.save_game(), "migration : original intact et protégé si la copie échoue")
	check(is_equal_approx(no_bak.money, 750.0) and no_bak.get_migration_backups().is_empty(), "migration : état neuf et aucune copie après échec de copie")
	no_bak.delete_save_files()
	no_bak.free()

	# Résultat converti invalide : refusé, sauvegarde d'origine restaurée.
	var f_invalid := FileAccess.open(save_path, FileAccess.WRITE)
	f_invalid.store_buffer(legacy_bytes)
	f_invalid.close()
	var invalid_mig := InvalidConversionGame.new()
	invalid_mig.setup(79)
	check(not invalid_mig.load_game(), "migration : résultat converti invalide refusé")
	check(FileAccess.get_file_as_bytes(save_path) == legacy_bytes, "migration : sauvegarde d'origine restaurée après résultat invalide")
	check(invalid_mig.get_migration_backups().size() == 1, "migration : copie horodatée créée avant validation")
	invalid_mig.delete_save_files()
	invalid_mig.free()

	# Échec d'écriture après conversion : la copie horodatée restaure aussi l'original.
	var f_boot := FileAccess.open(save_path, FileAccess.WRITE)
	f_boot.store_buffer(legacy_bytes)
	f_boot.close()
	var boot_mig := SaveFailingMigrationGame.new()
	boot_mig.setup(80)
	boot_mig.boot()
	check(FileAccess.get_file_as_bytes(save_path) == legacy_bytes, "migration : sauvegarde d'origine restaurée si l'écriture v3 échoue")
	check(is_equal_approx(boot_mig.money, 750.0) and boot_mig.get_migration_backups().size() == 1 and boot_mig._save_locked_for_failed_migration, "migration : partie neuve, sauvegarde verrouillée et copie conservée après échec d'écriture")
	check(not FileAccess.file_exists(save_path + ".restore.tmp") and not FileAccess.file_exists(save_path + ".restore.old"), "migration : restauration sans fichier temporaire après échec d'écriture")
	boot_mig.delete_save_files()
	boot_mig.free()

	# Échec de conversion suivi d'un démarrage : l'autosave ne doit pas écraser l'original restauré.
	_clean_saves()
	var f_guard := FileAccess.open(save_path, FileAccess.WRITE)
	f_guard.store_buffer(legacy_bytes)
	f_guard.close()
	var guarded := FailingConversionGame.new()
	guarded.setup(82)
	guarded.boot()
	check(not guarded.save_game() and not FileAccess.file_exists(save_path + ".bak") and FileAccess.get_file_as_bytes(save_path) == legacy_bytes, "migration : original restauré protégé de l'autosave et du .bak")
	check(guarded._save_locked_for_failed_migration and is_equal_approx(guarded.money, 750.0), "migration : partie neuve en mémoire, sauvegarde verrouillée")
	guarded.new_game()
	check(guarded.save_game() and int(guarded._read_save_file(save_path).get("save_version", 0)) == 3, "migration : nouvelle partie explicite réautorise la sauvegarde")
	guarded.delete_save_files()
	guarded.free()

	# Migration : ancienne sauvegarde sans Accueil (Atelier débloqué seul) reçoit l'Accueil de base.
	var legacy_rooms_game := TycoonGame.new()
	legacy_rooms_game.setup(88)
	legacy_rooms_game.start_fresh(false)
	legacy_rooms_game.unlocked_rooms = {"main_workshop": true}
	legacy_rooms_game.room_items = {"main_workshop": {"workbench": true}}
	check(legacy_rooms_game.save_game(), "migration Accueil : sauvegarde ancienne sans Accueil écrite")
	var legacy_rooms_loaded := TycoonGame.new()
	legacy_rooms_loaded.setup(89)
	check(legacy_rooms_loaded.load_game() and legacy_rooms_loaded.unlocked_rooms.has("reception") and legacy_rooms_loaded.unlocked_rooms.has("main_workshop") and legacy_rooms_loaded.room_items.get("main_workshop", {}).has("workbench"), "migration : ancienne sauvegarde Atelier débloqué reçoit l'Accueil de base")
	legacy_rooms_game.delete_save_files()
	legacy_rooms_game.free()
	legacy_rooms_loaded.free()
	g6.free()
	g7.free()
	g4.delete_save_files()
	check(not FileAccess.file_exists(save_path), "fichiers de sauvegarde nettoyés")
	g.free()
	g2.free()
	g3.free()
	g4.free()

func _test_p0_save_protection() -> void:
	print("[2b] P0 sauvegarde illisible : original protégé et choix explicite")
	_clean_saves()
	var save_p := TycoonGame.save_path
	# 1) Fichier principal illisible sans copie de secours valide.
	var corrupt_text := "{ sauvegarde illisible sans secours"
	var f := FileAccess.open(save_p, FileAccess.WRITE)
	f.store_string(corrupt_text)
	f.close()
	var g := TycoonGame.new()
	g.setup(910)
	g.boot()
	check(g.save_recovery_mode() == "blocked" and g._save_locked_for_unreadable_save, "illisible sans secours : sauvegarde verrouillée (blocked)")
	check(FileAccess.get_file_as_string(save_p) == corrupt_text, "illisible sans secours : original intact après démarrage")
	var preserved_blocked := g._unreadable_save_copy_path
	check(preserved_blocked != "" and FileAccess.file_exists(preserved_blocked) and FileAccess.get_file_as_string(preserved_blocked) == corrupt_text, "illisible sans secours : copie exacte de l'original conservée")
	check(not g.save_game() and FileAccess.get_file_as_string(save_p) == corrupt_text, "illisible sans secours : autosave et sauvegarde manuelle bloquées")
	check(is_equal_approx(g.money, 750.0), "illisible sans secours : partie neuve jouable en mémoire")
	g.new_game()
	check(not g._save_locked_for_unreadable_save and g.save_recovery_mode() == "" and not FileAccess.file_exists(preserved_blocked), "illisible sans secours : nouvelle partie explicite nettoie la copie et déverrouille")
	check(g.save_game() and not FileAccess.file_exists(preserved_blocked), "illisible sans secours : sauvegarde réactivée après nouvelle partie explicite")
	g.delete_save_files()
	g.free()

	# 2) Fichier principal illisible avec copie de secours valide.
	_clean_saves()
	var maker := TycoonGame.new()
	maker.setup(911)
	maker.start_fresh(false)
	maker.money = 1234.0
	check(maker.save_game(), "secours : première sauvegarde valide")
	maker.money = 5678.0
	check(maker.save_game(), "secours : deuxième sauvegarde (.bak à 1 234 €)")
	maker.free()
	var corrupt_backup := "{ sauvegarde principale abîmée"
	var f2 := FileAccess.open(save_p, FileAccess.WRITE)
	f2.store_string(corrupt_backup)
	f2.close()
	var gb := TycoonGame.new()
	gb.setup(912)
	gb.boot()
	check(gb.save_recovery_mode() == "backup" and gb._save_locked_for_unreadable_save, "illisible + secours : copie chargée mais écriture verrouillée")
	check(absf(gb.money - 1234.0) < 0.01, "illisible + secours : état de la copie de secours chargé (1 234 €)")
	check(FileAccess.get_file_as_string(save_p) == corrupt_backup, "illisible + secours : original intact au chargement")
	var preserved_backup := gb._unreadable_save_copy_path
	check(preserved_backup != "" and FileAccess.get_file_as_string(preserved_backup) == corrupt_backup, "illisible + secours : copie exacte de l'original conservée")
	check(not gb.save_game() and FileAccess.get_file_as_string(save_p) == corrupt_backup, "illisible + secours : original jamais écrasé avant accord")
	check(gb.accept_save_recovery() and not gb._save_locked_for_unreadable_save and gb.save_recovery_mode() == "", "illisible + secours : acceptation explicite déverrouille la sauvegarde")
	check(int(gb._read_save_file(save_p).get("save_version", 0)) == TycoonGame.SAVE_VERSION and absf(float(gb._read_save_file(save_p).get("money", 0.0)) - gb.money) < 0.01, "illisible + secours : copie de secours réécrite dans le fichier principal")
	check(FileAccess.file_exists(preserved_backup) and FileAccess.get_file_as_string(preserved_backup) == corrupt_backup, "illisible + secours : copie de l'original conservée après réécriture")
	gb.delete_save_files()
	check(not FileAccess.file_exists(preserved_backup) and not FileAccess.file_exists(save_p), "illisible + secours : nouvelle partie nettoie aussi les copies .unreadable")
	gb.free()

	# 3) Échec d'écriture au boot hors migration : la partie chargée reste en mémoire.
	_clean_saves()
	var writer := TycoonGame.new()
	writer.setup(913)
	writer.start_fresh(false)
	writer.money = 4321.0
	check(writer.save_game(), "boot échec écriture : sauvegarde valide témoin")
	var writer_data: Dictionary = writer._read_save_file(save_p)
	writer.free()
	writer_data["saved_at"] = Time.get_unix_time_from_system() - 3600.0
	var fw := FileAccess.open(save_p, FileAccess.WRITE)
	fw.store_string(JSON.stringify(writer_data, "\t"))
	fw.close()
	var fail_boot := SaveFailingGame.new()
	fail_boot.setup(914)
	fail_boot.boot()
	check(fail_boot.money > 4321.0 and fail_boot.repairs_completed > 0, "boot échec écriture hors migration : partie chargée et hors ligne conservées (%.2f €)" % fail_boot.money)
	check(not fail_boot._save_locked_for_failed_migration and not fail_boot._save_locked_for_unreadable_save and fail_boot.save_recovery_mode() == "", "boot échec écriture hors migration : pas de fausse sauvegarde incompatible ni de verrou")
	check(absf(float(fail_boot._read_save_file(save_p).get("money", 0.0)) - 4321.0) < 0.01, "boot échec écriture hors migration : sauvegarde disque d'origine non écrasée")
	fail_boot.delete_save_files()
	fail_boot.free()

	# 4) .bak illisible avec principal sain : copie conservée avant remplacement.
	_clean_saves()
	var maker2 := TycoonGame.new()
	maker2.setup(915)
	maker2.start_fresh(false)
	maker2.money = 1111.0
	check(maker2.save_game(), ".bak illisible : sauvegarde principale valide")
	maker2.money = 2222.0
	check(maker2.save_game(), ".bak illisible : .bak témoin valide")
	maker2.free()
	var corrupt_bak := "{ ancien .bak illisible"
	var fb2 := FileAccess.open(save_p + ".bak", FileAccess.WRITE)
	fb2.store_string(corrupt_bak)
	fb2.close()
	var gbak := TycoonGame.new()
	gbak.setup(916)
	gbak.boot()
	check(gbak.save_recovery_mode() == "" and absf(gbak.money - 2222.0) < 0.01, ".bak illisible : principal sain chargé sans verrouillage (2 222 €)")
	var bak_copy := gbak._unreadable_save_copy_path
	check(bak_copy != "" and FileAccess.file_exists(bak_copy) and FileAccess.get_file_as_string(bak_copy) == corrupt_bak, ".bak illisible : copie exacte conservée avant remplacement")
	check(gbak.save_game() and int(gbak._read_save_file(save_p + ".bak").get("save_version", 0)) == TycoonGame.SAVE_VERSION, ".bak illisible : remplacé par un .bak valide après sauvegarde")
	check(FileAccess.file_exists(bak_copy) and FileAccess.get_file_as_string(bak_copy) == corrupt_bak, ".bak illisible : copie de l'ancien .bak toujours présente")
	gbak.delete_save_files()
	gbak.free()

	# 5) Migration v2 depuis .bak valide alors que le principal est illisible.
	_clean_saves()
	var legacy_v2 := {
		"godot_port": true, "save_version": 2, "saved_at": Time.get_unix_time_from_system(),
		"money": 3333.0, "reputation": 10.0, "shop_level_index": 0, "cash_desk_level": 0,
		"purchased_ids": [], "completed_trainings": [], "unlocked_rooms": [], "room_items": {},
		"bench_levels": {}, "bench_staff": {}, "bench_jobs": {}, "bench_completed": {},
		"employees": [], "customers": [], "contracts_active": {}, "contracts_completed": [], "ops": {},
	}
	var f_v2 := FileAccess.open(save_p + ".bak", FileAccess.WRITE)
	f_v2.store_string(JSON.stringify(legacy_v2, "\t"))
	f_v2.close()
	var corrupt_v2 := "{ principal illisible avec migration"
	var f_cv2 := FileAccess.open(save_p, FileAccess.WRITE)
	f_cv2.store_string(corrupt_v2)
	f_cv2.close()
	var gm := TycoonGame.new()
	gm.setup(917)
	gm.boot()
	check(gm.save_recovery_mode() == "backup" and gm._loaded_with_changes and absf(gm.money - 3333.0) < 0.01, "migration .bak v2 + principal illisible : copie chargée en mémoire, écriture verrouillée")
	check(not gm.save_game() and FileAccess.get_file_as_string(save_p) == corrupt_v2, "migration .bak v2 + principal illisible : original intact avant accord")
	check(gm.accept_save_recovery() and not gm._save_locked_for_unreadable_save and not gm._loaded_with_changes and gm.save_recovery_mode() == "", "migration .bak v2 + principal illisible : acceptation explicite déverrouille")
	check(int(gm._read_save_file(save_p).get("save_version", 0)) == TycoonGame.SAVE_VERSION and absf(float(gm._read_save_file(save_p).get("money", 0.0)) - 3333.0) < 0.01, "migration .bak v2 + principal illisible : sauvegarde v3 écrite après accord")
	check(gm.get_migration_backups().size() == 1, "migration .bak v2 + principal illisible : copie horodatée conservée")
	gm.delete_save_files()
	gm.free()

func _test_p1_menus_and_balance() -> void:
	print("[3e] P1 menus et équilibrage : contrastes, alertes, cartes, durées, établi, promesses, modules, qualité figée")
	_clean_saves()

	# 1) Contrastes de la palette des menus (WCAG AA texte normal >= 4,5:1).
	var contrast_pairs := [
		["sous-titres sur le fond du menu", GameHUD.C_PET_SUBTEXT, GameHUD.C_PET_ROOM_BG],
		["texte atténué sur le fond du menu", GameHUD.C_MUTED, GameHUD.C_PET_ROOM_BG],
		["sous-titres sur carte employé", GameHUD.C_PET_SUBTEXT, GameHUD.C_PET_NAVY],
		["sous-titres sur carte verrouillée", GameHUD.C_PET_SUBTEXT, GameHUD.C_PANEL_LOCKED],
		["titres de section sur le fond du menu", GameHUD.C_GOLD, GameHUD.C_PET_ROOM_BG],
		["titres sur bandeau bleu foncé", GameHUD.C_PET_TEXT, GameHUD.C_PET_BLUE_DARK],
		["texte de l'onglet actif", GameHUD.C_PET_DARK, GameHUD.C_PET_BLUE],
		["bouton ANNULER", GameHUD.C_PET_TEXT, GameHUD.C_PET_NAVY],
		["raison orange sur carte employé", GameHUD.C_WARN, GameHUD.C_PET_NAVY],
		["salaire/effectif or sur carte employé", GameHUD.C_PET_GOLD, GameHUD.C_PET_NAVY],
		["bouton désactivé", Color(0.93, 0.95, 1.0), Color(0.16, 0.25, 0.40)],
		["bouton vert clair : texte sombre", GameHUD.C_PET_DARK, GameHUD.C_PET_GREEN],
		["bouton rouge sombre : texte clair", GameHUD.C_PET_TEXT, Color(0.62, 0.11, 0.12)],
		["bouton bleu : texte blanc", GameHUD.C_WHITE, GameHUD.C_BLUE],
	]
	var weak_contrasts: Array = []
	for pair in contrast_pairs:
		var ratio := _contrast_ratio(pair[1], pair[2])
		if ratio < 4.5:
			weak_contrasts.append("%s (%.2f)" % [str(pair[0]), ratio])
	check(weak_contrasts.is_empty(), "contrastes menus : textes secondaires et boutons >= 4,5:1%s" % ("" if weak_contrasts.is_empty() else " — faibles : " + ", ".join(weak_contrasts)))

	# Contrastes réels des boutons PET procéduraux : fond StyleBoxFlat de chaque état × texte.
	var pet_kinds := ["normal", "green", "red", "armed", "owned", "active", "disabled"]
	var pet_states := ["normal", "hover", "pressed", "hover_pressed", "disabled"]
	var pet_contrast_issues: Array = []
	var pet_min_ratio := 99.0
	var style_host := GameHUD.new()
	for kind in pet_kinds:
		var fg_pet := GameHUD._pet_button_fg(kind)
		var tmp_btn := Button.new()
		style_host._style_pet_button(tmp_btn, kind, 8.0, 4.0)
		for state in pet_states:
			var sb_pet = tmp_btn.get_theme_stylebox(state)
			if not (sb_pet is StyleBoxFlat):
				pet_contrast_issues.append("%s/%s : StyleBoxFlat absent" % [kind, state])
				continue
			var bg_pet: Color = (sb_pet as StyleBoxFlat).bg_color
			var state_min := _contrast_ratio(fg_pet, bg_pet)
			pet_min_ratio = minf(pet_min_ratio, state_min)
			if state_min < 4.5:
				pet_contrast_issues.append("%s/%s %.2f:1" % [kind, state, state_min])
		for color_key in ["font_color", "font_hover_color", "font_disabled_color"]:
			if not tmp_btn.get_theme_color(color_key).is_equal_approx(fg_pet):
				pet_contrast_issues.append("%s : couleur de texte incohérente" % kind)
		tmp_btn.free()
	style_host.free()
	check(pet_contrast_issues.is_empty() and pet_min_ratio >= 4.5, "contrastes réels des boutons PET : fonds procéduraux et états >= 4,5:1 (minimum %.2f:1)%s" % [pet_min_ratio, "" if pet_contrast_issues.is_empty() else " — " + ", ".join(pet_contrast_issues)])

	# 2) Durées lisibles.
	var gd := TycoonGame.new()
	gd.setup(5101)
	gd.start_fresh(false)
	check(gd.fmt_rep(2000.0) == "2 000,0" and gd.fmt_rep(10.0) == "10,0" and gd.fmt_rep(-1234.5) == "-1 234,5", "réputation : la virgule et les décimales restent hors du groupement des milliers")
	check(gd.fmt_duration(45.0) == "45 s" and gd.fmt_duration(600.0) == "10 min", "durées : secondes et minutes lisibles (45 s, 10 min)")
	check(gd.fmt_duration(834.0) == "13 min 54 s" and gd.fmt_duration(900.0) == "15 min" and gd.fmt_duration(1800.0) == "30 min", "durées : 834 s → 13 min 54 s, 900 s → 15 min, 1 800 s → 30 min")
	check(gd.fmt_duration(3600.0) == "1 h" and gd.fmt_duration(5400.0) == "1 h 30 min", "durées : heures lisibles (1 h, 1 h 30 min)")
	check(gd.start_contract("contract_start"), "durées : contrat « Premiers pas » activé")
	gd.contracts_active["contract_start"]["remaining"] = 834.0
	var active_contract_row := _find_menu_row(gd.get_menu_rows("contracts"), "contract_active_contract_start")
	var active_sub := str(active_contract_row.get("subtitle", ""))
	check(active_sub.contains("Reste : 13 min 54 s") and not active_sub.contains("834 s") and not active_sub.contains(" s restantes"), "menu contrats : temps restant lisible (%s)" % active_sub)
	var gd2 := TycoonGame.new()
	gd2.setup(5102)
	gd2.start_fresh(false)
	var avail_row := _find_menu_row(gd2.get_menu_rows("contracts"), "contract_contract_start")
	var avail_sub := str(avail_row.get("subtitle", ""))
	check(avail_sub.contains("Durée : 10 min") and not avail_sub.contains("600 s"), "menu contrats : durée disponible lisible (%s)" % avail_sub)
	var gd3 := TycoonGame.new()
	gd3.setup(5103)
	gd3.start_fresh(false)
	gd3.purchased_ids["training_tablette"] = true
	gd3.reputation = 60.0
	var avail_tab := _find_menu_row(gd3.get_menu_rows("contracts"), "contract_contract_tablets")
	var avail_tab_sub := str(avail_tab.get("subtitle", ""))
	check(avail_tab_sub.contains("Durée : 15 min") and not avail_tab_sub.contains("900 s"), "menu contrats : contrat long lisible en minutes (%s)" % avail_tab_sub)
	var gd_off := TycoonGame.new()
	gd_off.setup(5104)
	gd_off.start_fresh(false)
	TestHelpers.add_full_money(gd_off)
	TestHelpers.add_full_reputation(gd_off)
	gd_off.upgrade_shop()
	gd_off.purchase_workbench()
	gd_off.hire_technician("tech_apprentice")
	gd_off.hire_technician("tech_apprentice")
	check(not gd_off.apply_offline_progress(Time.get_unix_time_from_system() - 45.0) and gd_off.last_offline_summary.is_empty(), "hors ligne : 45 s ne donnent rien même avec deux établis")
	check(gd_off.apply_offline_progress(Time.get_unix_time_from_system() - 75.0) and int(gd_off.last_offline_summary.repairs) == 2, "hors ligne : 75 s donnent une réparation par établi actif")
	check(gd_off._pending_offline_text.contains("1 min") and gd_off._pending_offline_text.contains(" s)"), "hors ligne : durée lisible en minutes et secondes (%s)" % gd_off._pending_offline_text)
	check(TycoonEconomy.offline_rewards(59.99, 12).is_empty() and TycoonEconomy.offline_rewards(60.0, 12).repairs == 12 and TycoonEconomy.offline_rewards(119.99, 3).repairs == 3, "hors ligne : seules les minutes entières de chaque établi comptent")
	gd.delete_save_files()
	gd.free()
	gd2.delete_save_files()
	gd2.free()
	gd3.delete_save_files()
	gd3.free()
	gd_off.delete_save_files()
	gd_off.free()

	# 3) 3e établi du Petit Atelier, promesses de déblocage et modules dominés.
	var gb := TycoonGame.new()
	gb.setup(5110)
	gb.start_fresh(false)
	gb.money = 100000.0
	gb.reputation = 100.0
	var shop_up := _find_menu_row(gb.get_menu_rows("shop"), "shop_upgrade")
	var shop_sub := str(shop_up.get("subtitle", ""))
	check(shop_sub.contains("Atelier") and shop_sub.contains("achat séparé") and not shop_sub.contains("Débloque la pièce"), "promesse boutique : l'Atelier annoncé précise l'achat séparé (%s)" % shop_sub)
	var old_promise_hits := 0
	for tab_name in ["shop", "workbenches", "tools", "contracts", "system"]:
		for menu_row in gb.get_menu_rows(tab_name):
			if str(menu_row.get("subtitle", "")).contains("Débloque la pièce"):
				old_promise_hits += 1
	check(old_promise_hits == 0, "promesses : plus aucune annonce « Débloque la pièce » pour une pièce payante")
	var tools_rows := gb.get_menu_rows("tools")
	var formations_title := ""
	var smartphone_sub := ""
	var tablet_sub := ""
	for tool_row in tools_rows:
		if str(tool_row.get("type", "")) == "section" and str(tool_row.get("title", "")).begins_with("FORMATIONS"):
			formations_title = str(tool_row.get("title", ""))
		if str(tool_row.get("key", "")) == "training_training_android":
			smartphone_sub = str(tool_row.get("subtitle", ""))
		if str(tool_row.get("key", "")) == "training_training_tablette":
			tablet_sub = str(tool_row.get("subtitle", ""))
	check(formations_title != "" and not formations_title.contains("débloquent des catégories") and not smartphone_sub.contains("Débloque") and smartphone_sub.contains("+10 % vitesse") and smartphone_sub.contains("+10 % qualité"), "promesse formations : titre exact et Smartphones sans faux déblocage (%s / %s)" % [formations_title, smartphone_sub])
	check(tablet_sub.contains("Débloque : Tablette"), "promesse formations : Tablettes annonce bien sa catégorie")
	check(gb.upgrade_shop() and gb.shop_level_index == 1, "3e établi : Petit Atelier acheté")
	check(gb.purchase_workbench() and gb.purchase_workbench() and gb.bench_levels.has("bench_3") and gb.bench_levels.size() == 3, "3e établi : 2e et 3e établis achetés au Petit Atelier")
	var slot3: Dictionary = gb.slot_def("bench_3")
	var slot3_ok: bool = str(slot3.get("gating_room", "")) == "main_workshop" and gb.room_def("main_workshop").slots.has("bench_3") and not gb.room_def("storage").slots.has("bench_3") and str(gb.room_def("storage").get("description", "")).contains("4 à 6") and not str(gb.room_def("storage").get("description", "")).contains("3 à 6")
	check(slot3_ok and gb.is_room_unlocked_for_slot("bench_3") and gb.slot_room_id("bench_3") == "reception" and gb.max_benches() == 3 and gb.max_technicians() == 3, "3e établi : rattaché à l'Atelier principal, hybride dans l'Accueil, capacité 3/3 cohérente")
	check(str(gb.next_free_bench_slot().get("id", "")) == "bench_4" and not gb.is_room_unlocked_for_slot("bench_4") and not gb.purchase_workbench(), "3e établi : capacité Petit Atelier = 3, l'établi suivant exige la Réserve")
	check(gb.hire_technician("tech_apprentice") and gb.hire_technician("tech_apprentice") and gb.hire_technician("tech_apprentice") and not gb.hire_technician("tech_apprentice") and gb.hired_tech_count() == 3, "3e établi : 3 techniciens peuvent occuper les 3 établis du Petit Atelier")
	var slot3_local: Vector2 = slot3.get("local", slot3.pos)
	var slot1_local: Vector2 = gb.slot_def("bench_1").get("local", gb.slot_def("bench_1").pos)
	var slot2_local: Vector2 = gb.slot_def("bench_2").get("local", gb.slot_def("bench_2").pos)
	var slot3_free: bool = absf(slot3_local.x) <= 6.2 and absf(slot3_local.y) <= 3.3 and slot3_local.distance_to(slot1_local) >= 1.8 and slot3_local.distance_to(slot2_local) >= 1.8
	var item_sizes3 := {"table": Vector2(1.1, 0.72), "monitor": Vector2(1.0, 0.62), "machine": Vector2(0.85, 0.6), "bench": Vector2(1.2, 0.65), "plant": Vector2(0.84, 0.84), "cabinet": Vector2(1.0, 0.62), "shelf": Vector2(1.55, 0.62), "chair": Vector2(0.66, 0.64)}
	for it in gb.room_build_items("main_workshop"):
		var sz3: Vector2 = item_sizes3.get(str(it.type), Vector2(0.8, 0.8)) * Vector2(float(it.scale.x), float(it.scale.z))
		var frect3 := Rect2(float(it.local.x) - sz3.x * 0.5, float(it.local.y) - sz3.y * 0.5, sz3.x, sz3.y)
		if frect3.intersects(Rect2(slot3_local.x - 0.79, slot3_local.y - 0.41, 1.58, 0.85)):
			slot3_free = false
	check(slot3_free, "3e établi : posé dans l'Atelier principal sans chevauchement")
	var bonuses: Dictionary = gb.c.room_bonuses
	check(float(bonuses["storage_inventory"].get("speed", 0.0)) > float(bonuses["storage_worktable"].get("speed", 0.0)), "modules : Armoire d'inventaire (1 600 €) > Table de préparation (900 €) en vitesse")
	check(float(bonuses["lab_cleanroom"].get("quality", 0.0)) > float(bonuses["lab_diagnostic"].get("quality", 0.0)), "modules : Zone propre (3 500 €) > Poste de diagnostic (2 200 €) en qualité")
	check(float(bonuses["showcase_pedestal"].get("instant_rep", 0.0)) > float(bonuses["showcase_plants"].get("instant_rep", 0.0)), "modules : Présentoir principal (3 000 €) > Décoration prestige (1 800 €) en réputation")
	check(int(bonuses["reception_counter"].get("seats", 0)) > int(bonuses["reception_seats"].get("seats", 0)), "modules : Comptoir d'accueil (1 000 €) > Zone d'attente (650 €) en places")
	var defs_by_id: Dictionary = {}
	for room_key in gb.c.room_items.keys():
		for item_def in gb.c.room_items[room_key]:
			defs_by_id[str(item_def.id)] = item_def
	var effects_ok: bool = str((defs_by_id.get("storage_inventory", {}) as Dictionary).get("effect", "")).contains("+8 %") and str((defs_by_id.get("lab_cleanroom", {}) as Dictionary).get("effect", "")).contains("+22 %") and str((defs_by_id.get("showcase_pedestal", {}) as Dictionary).get("effect", "")).contains("+120") and str((defs_by_id.get("reception_counter", {}) as Dictionary).get("effect", "")).contains("+3 places")
	check(effects_ok, "modules : textes d'effet alignés sur les bonus rééquilibrés")
	var dominated: Array = []
	for room_key in gb.c.room_items.keys():
		var room_defs: Array = gb.c.room_items[room_key]
		for cheap in room_defs:
			var cheap_b: Dictionary = gb.c.room_bonuses.get(str(cheap.id), {})
			for dear in room_defs:
				if cheap.id == dear.id or float(dear.cost) <= float(cheap.cost):
					continue
				var dear_b: Dictionary = gb.c.room_bonuses.get(str(dear.id), {})
				var stat_keys: Dictionary = {}
				for k in cheap_b.keys():
					stat_keys[k] = true
				for k in dear_b.keys():
					stat_keys[k] = true
				var all_le := true
				for k in stat_keys.keys():
					if float(dear_b.get(k, 0.0)) > float(cheap_b.get(k, 0.0)) + 0.0001:
						all_le = false
						break
				if all_le:
					dominated.append("%s (%s > %s)" % [str(dear.id), gb.fmt_money(float(dear.cost)), str(cheap.id)])
	check(dominated.is_empty(), "modules : aucun module plus cher strictement dominé%s" % ("" if dominated.is_empty() else " — " + ", ".join(dominated)))
	gb.delete_save_files()
	gb.free()

	# 4) Qualité figée au démarrage de la réparation.
	_clean_saves()
	var gq := TycoonGame.new()
	gq.setup(5120)
	gq.start_fresh(false)
	gq.money = 50000.0
	check(gq.hire_technician("tech_apprentice"), "qualité figée : Apprenti embauché")
	var dev_q := str(gq.c.devices[0].id)
	var cust_q := _make_test_customer("cust_quality", dev_q)
	cust_q.intake_complete = true
	cust_q.arrived = true
	cust_q.patience = 100.0
	cust_q.max_patience = 100.0
	cust_q.satisfaction = 0.75
	gq.customers.append(cust_q)
	var q_start := gq.repair_quality_modifier("bench_1")
	check(gq._try_auto_assign("bench_1"), "qualité figée : réparation démarrée")
	var raw_q_job = gq.bench_jobs.get("bench_1", null)
	var job_q: Dictionary = raw_q_job if typeof(raw_q_job) == TYPE_DICTIONARY else {}
	check(not job_q.is_empty() and job_q.has("quality_mod") and is_equal_approx(float(job_q.get("quality_mod", -1.0)), q_start), "qualité figée : qualité enregistrée au démarrage (%.3f)" % q_start)
	check(gq.save_game(), "qualité figée : sauvegarde avec réparation en cours")
	var gq_load := TycoonGame.new()
	gq_load.setup(5121)
	check(gq_load.load_game(), "qualité figée : sauvegarde rechargée")
	var raw_loaded = gq_load.bench_jobs.get("bench_1", null)
	var ljob: Dictionary = raw_loaded if typeof(raw_loaded) == TYPE_DICTIONARY else {}
	check(not ljob.is_empty() and is_equal_approx(float(ljob.get("quality_mod", -1.0)), q_start), "qualité figée : instantané conservé après sauvegarde/chargement")
	gq_load.delete_save_files()
	gq_load.free()
	# Job terminé en attente de caisse : l'instantané survit aussi à la sauvegarde/chargement.
	var gc := TycoonGame.new()
	gc.setup(5123)
	gc.start_fresh(false)
	gc.money = 50000.0
	check(gc.hire_technician("tech_apprentice"), "qualité figée : Apprenti embauché pour le job terminé")
	var dev_qc := str(gc.c.devices[0].id)
	var cust_qc := _make_test_customer("cust_quality_done", dev_qc)
	cust_qc.intake_complete = true
	cust_qc.arrived = true
	cust_qc.patience = 100.0
	cust_qc.max_patience = 100.0
	cust_qc.satisfaction = 0.75
	gc.customers.append(cust_qc)
	var qc_start := gc.repair_quality_modifier("bench_1")
	check(gc._try_auto_assign("bench_1"), "qualité figée : réparation du job terminé démarrée")
	gc._complete_repair("bench_1")
	var raw_qc_done = gc.bench_completed.get("bench_1", null)
	var qc_done: Dictionary = raw_qc_done if typeof(raw_qc_done) == TYPE_DICTIONARY else {}
	check(not qc_done.is_empty() and gc.save_game(), "qualité figée : job terminé sauvegardé en attente de caisse")
	var gc_load := TycoonGame.new()
	gc_load.setup(5124)
	check(gc_load.load_game(), "qualité figée : sauvegarde du job terminé rechargée")
	var raw_qc_loaded = gc_load.bench_completed.get("bench_1", null)
	var qc_loaded: Dictionary = raw_qc_loaded if typeof(raw_qc_loaded) == TYPE_DICTIONARY else {}
	check(not qc_loaded.is_empty() and qc_loaded.has("quality_mod") and is_equal_approx(float(qc_loaded.get("quality_mod", -1.0)), qc_start), "qualité figée : instantané d'un job terminé conservé après sauvegarde/chargement")
	gc_load.delete_save_files()
	gc_load.free()
	gc.delete_save_files()
	gc.free()
	# Repli à l'encaissement si l'instantané manque ou est invalide : qualité actuelle, sans plantage.
	var gf := TycoonGame.new()
	gf.setup(5126)
	gf.start_fresh(false)
	gf.money = 50000.0
	gf.hire_technician("tech_apprentice")
	var dev_gf := str(gf.c.devices[0].id)
	var cust_gf := _make_test_customer("cust_quality_fallback", dev_gf)
	cust_gf.intake_complete = true
	cust_gf.arrived = true
	cust_gf.patience = 100.0
	cust_gf.max_patience = 100.0
	cust_gf.satisfaction = 0.75
	gf.customers.append(cust_gf)
	gf._try_auto_assign("bench_1")
	gf._complete_repair("bench_1")
	var raw_gf_job = gf.bench_completed.get("bench_1", null)
	if typeof(raw_gf_job) == TYPE_DICTIONARY:
		(raw_gf_job as Dictionary)["quality_mod"] = -1.0
	var qf_current := gf.repair_quality_modifier("bench_1")
	var sat_gf := 0.75 + gf.total_satisfaction_bonus()
	gf._complete_checkout("bench_1", "cust_quality_fallback")
	check(gf.ops.review_history.size() == 1 and is_equal_approx(float(gf.ops.review_history[0].rating), TycoonEconomy.review_rating(qf_current, sat_gf)), "qualité figée : instantané invalide ignoré au profit de la qualité actuelle")
	gf.delete_save_files()
	gf.free()
	gq.room_items["main_workshop"] = {"tool_cabinet": true}
	gq.bench_levels["bench_1"] = 2
	var q_later := gq.repair_quality_modifier("bench_1")
	check(q_later > q_start + 0.15, "qualité figée : la qualité recalculée augmente après achats (%.3f → %.3f)" % [q_start, q_later])
	var sat_q := 0.75 + gq.total_satisfaction_bonus()
	gq._complete_repair("bench_1")
	gq._complete_checkout("bench_1", "cust_quality")
	var rating_frozen := float(gq.ops.review_history[0].rating)
	var rating_expected := TycoonEconomy.review_rating(q_start, sat_q)
	var rating_if_current := TycoonEconomy.review_rating(q_later, sat_q)
	check(is_equal_approx(rating_frozen, rating_expected) and absf(rating_frozen - rating_if_current) > 0.05, "qualité figée : avis/qualité calculés avec l'instantané de départ (%.2f au lieu de %.2f)" % [rating_frozen, rating_if_current])
	gq.delete_save_files()
	gq.free()
	var gold := TycoonGame.new()
	gold.setup(5122)
	gold.start_fresh(false)
	var dev_old := str(gold.c.devices[0].id)
	var cust_old := _make_test_customer("cust_legacy_snapshot", dev_old)
	cust_old.intake_complete = true
	gold.customers.append(cust_old)
	gold.bench_jobs["bench_1"] = {"job_id": "job_legacy_snapshot", "customer_id": "cust_legacy_snapshot", "device_id": dev_old, "base_time": 10.0, "remaining": 5.0, "price": 100.0, "quoted": 100.0}
	gold._cleanup_loaded_jobs()
	var raw_old_job = gold.bench_jobs.get("bench_1", null)
	var old_job: Dictionary = raw_old_job if typeof(raw_old_job) == TYPE_DICTIONARY else {}
	check(not old_job.is_empty() and old_job.has("quality_mod") and is_equal_approx(float(old_job.get("quality_mod", -1.0)), gold.repair_quality_modifier("bench_1")), "qualité figée : ancien job sans champ reçoit un instantané au chargement")
	gold.delete_save_files()
	gold.free()
	var gr := TycoonGame.new()
	gr.setup(5125)
	gr.start_fresh(false)
	var dev_r: Dictionary = gr.c.devices[0]
	var sat_r := 0.35
	var rating_r := TycoonEconomy.review_rating(1.0, sat_r)
	gr._report_repair_operations(dev_r, 1.0, sat_r, str(dev_r.id))
	var rev_text := str(gr.ops.review_history[0].text)
	check(rating_r >= TycoonEconomy.WARRANTY_THRESHOLD and rating_r < 3.5 and not TycoonEconomy.warranty_triggered(rating_r) and int(gr.ops.pending_warranty) == 0 and not rev_text.contains("déçu") and rev_text.contains("correcte"), "avis : pas de texte « déçu » entre 3,4 et 3,5 (note %.2f, texte « %s »)" % [rating_r, rev_text])
	gr.delete_save_files()
	gr.free()

	# 5) HUD : cartes employés regroupées, alertes sobres et lisibilité.
	var gA := TycoonGame.new()
	root.add_child(gA)
	gA.setup(5130)
	gA.start_fresh(false)
	gA.money = 100000.0
	gA.reputation = 100.0
	check(gA.upgrade_shop() and gA.purchase_workbench(), "HUD employés : Petit Atelier et 2e établi prêts")
	check(gA.hire_technician("tech_apprentice") and gA.hire_technician("tech_apprentice") and gA.hire_cashier("cashier_host"), "HUD employés : 2 techniciens et 1 caissier embauchés")
	var hudA := GameHUD.new()
	root.add_child(hudA)
	hudA.setup(gA, null)
	hudA.open_room("reception")
	hudA.room_tabs["tech_hire"].pressed.emit()
	await process_frame
	await process_frame
	var staffA := _staff_box(hudA)
	check(staffA != null, "HUD personnel : bloc personnel présent dans la fiche de l'Accueil, sous les modules")
	var rowsA := gA.get_room_staff_rows("reception")
	var tech_cards := 0
	var cash_cards := 0
	var fire_rows := 0
	var grouped_ok := true
	for row in rowsA:
		var rk := str(row.get("key", ""))
		if rk.begins_with("tech_promo_") or rk.begins_with("tech_max_"):
			tech_cards += 1
			var sec_act_a: Callable = row.get("secondary_action", Callable())
			if not (str(row.get("secondary_key", "")) == "tech_fire_" + str(row.get("employee_id", "")) and bool(row.get("secondary_danger", false)) and str(row.get("secondary_button", "")) == "LICENCIER" and sec_act_a.is_valid()):
				grouped_ok = false
		elif rk.begins_with("tech_fire_"):
			fire_rows += 1
		if rk.begins_with("cashier_promo_") or rk.begins_with("cashier_max_"):
			cash_cards += 1
		elif rk.begins_with("cashier_fire_"):
			fire_rows += 1
	check(tech_cards == 2 and cash_cards == 1 and fire_rows == 0 and grouped_ok, "cartes employés : une seule ligne par employé (2 techniciens + 1 caissier), licenciement regroupé")
	var hud_tech_cards := 0
	var hud_cash_cards := 0
	for row in rowsA:
		if not row.has("employee_id"):
			continue
		var token: String = row.key
		var tile: Button = hudA.room_tabs.get(token)
		check(tile != null and tile.find_child("Portrait", true, false) != null, "HUD : un portrait par employé dans la grille des objets")
		if tile == null:
			continue
		tile.pressed.emit()
		staffA = _staff_box(hudA)
		var is_tech := token.begins_with("tech_")
		if is_tech:
			hud_tech_cards += 1
		else:
			hud_cash_cards += 1
		var totals := _staff_flat(staffA)
		check(staffA.find_children("Row_*", "", true, false).size() == 1 and _card_child(staffA, "Row_" + token, "EmployeeButton") != null and _card_child(staffA, "Row_" + token, "FireButton") != null, "HUD : une seule fiche active, promotion et licenciement pour " + token)
		check(totals.count("TOTAL :") == 1 and totals.contains("TOTAL : -36 €/min" if is_tech else "TOTAL : -18 €/min"), "HUD : un total de salaires pour le métier sélectionné")
		check(staffA.find_children("WageLabel", "Label", true, false).size() == 1 and staffA.find_child("AlertTriangle", true, false) == null, "HUD : salaire individuel sans fausse alerte")
	check(hud_tech_cards == 2 and hud_cash_cards == 1, "HUD : deux techniciens distincts et un caissier")
	hudA.room_tabs["tech_promo_" + str(gA.tech_employees()[0].id)].pressed.emit()
	staffA = _staff_box(hudA)
	var min_rows_font := 99
	for lbl_raw in staffA.find_children("*", "Label", true, false):
		var lbl_a := lbl_raw as Label
		if lbl_a.text.strip_edges() != "":
			min_rows_font = mini(min_rows_font, lbl_a.get_theme_font_size("font_size"))
	var card_contrast_ok := true
	var min_card_font := 99
	for node in staffA.get_children():
		if not str(node.name).begins_with("Row_"):
			continue
		for lbl_raw in node.find_children("*", "Label", true, false):
			var lbl_card := lbl_raw as Label
			if lbl_card.text.strip_edges() == "":
				continue
			min_card_font = mini(min_card_font, lbl_card.get_theme_font_size("font_size"))
			var col_card := lbl_card.get_theme_color("font_color")
			var parent_walk := lbl_card.get_parent()
			var inside_button := false
			while parent_walk != null and parent_walk != node:
				if parent_walk is Button:
					inside_button = true
					break
				parent_walk = parent_walk.get_parent()
			if inside_button:
				var pet_fg_ok := col_card.is_equal_approx(GameHUD._pet_button_fg("green")) or col_card.is_equal_approx(GameHUD._pet_button_fg("red")) or col_card.is_equal_approx(GameHUD._pet_button_fg("disabled"))
				if not pet_fg_ok:
					card_contrast_ok = false
				continue
			if _contrast_ratio(col_card, GameHUD.C_PET_NAVY) < 4.5 or col_card.is_equal_approx(GameHUD.C_PET_RED_VIF):
				card_contrast_ok = false
	check(min_rows_font >= 12 and min_card_font >= 12 and card_contrast_ok, "lisibilité menus : textes des lignes >= 12 px, contrastes des cartes >= 4,5:1 et aucun rouge d'alerte")
	var tabs_min := 99
	for tab_key in hudA.tab_buttons.keys():
		var tab_btn: Button = hudA.tab_buttons[tab_key]
		tabs_min = mini(tabs_min, tab_btn.get_theme_font_size("font_size"))
	var cancel_node: Button = null
	for btn_raw in hudA.root.find_children("*", "Button", true, false):
		var btn_c := btn_raw as Button
		if btn_c.text == "ANNULER":
			cancel_node = btn_c
			break
	var cancel_ok := cancel_node != null and cancel_node.get_theme_font_size("font_size") >= 12 and _contrast_ratio(cancel_node.get_theme_color("font_color"), GameHUD.C_PET_NAVY) >= 4.5
	check(tabs_min >= 11 and cancel_ok, "lisibilité menus : onglets >= 11 px et bouton ANNULER lisible (>= 12 px, contraste >= 4,5:1)")
	var first_fire: Button = null
	for node in staffA.get_children():
		var nm_fire := str(node.name)
		if nm_fire.begins_with("Row_tech_promo_") or nm_fire.begins_with("Row_tech_max_"):
			first_fire = node.find_child("FireButton", true, false) as Button
			if first_fire != null:
				break
	if first_fire != null:
		var tech_before_fire := gA.hired_tech_count()
		first_fire.pressed.emit()
		var fire_armed_ok := hudA.confirm_key.begins_with("tech_fire_") and hudA.root.find_child("ConfirmPanel", true, false) == null
		await process_frame
		staffA = _staff_box(hudA)
		var armed_fire: Array = staffA.find_children("FireButton", "Button", true, false) if staffA != null else []
		var armed_label_ok := false
		for fb_raw in armed_fire:
			var al := (fb_raw as Node).find_child("ActionLabel", true, false) as Label
			if al != null and al.text == "CONFIRMER":
				armed_label_ok = true
		check(fire_armed_ok and armed_label_ok, "HUD employés : le bouton LICENCIER de la carte regroupée arme la confirmation")
		hudA._confirm_armed()
		await process_frame
		var staffA_after := _staff_box(hudA)
		check(gA.hired_tech_count() == tech_before_fire - 1 and hudA.confirm_key == "" and hudA.root.find_child("ConfirmPanel", true, false) == null and staffA_after != null, "HUD employés : le licenciement confirmé depuis la carte regroupée de la fiche est exécuté")
	else:
		check(false, "HUD employés : bouton FireButton introuvable")
	hudA.queue_free()
	gA.delete_save_files()
	gA.queue_free()
	await process_frame

	# 6) Effectif au complet : signalement sobre, sans triangle ni rouge.
	var gB := TycoonGame.new()
	root.add_child(gB)
	gB.setup(5131)
	gB.start_fresh(false)
	gB.money = 100000.0
	check(gB.hire_technician("tech_apprentice") and gB.hire_cashier("cashier_host"), "alertes : effectif Garage complet (1 technicien, 1 caissier)")
	var hudB := GameHUD.new()
	root.add_child(hudB)
	hudB.setup(gB, null)
	hudB.open_room("reception")
	await process_frame
	await process_frame
	var staffB := _staff_box(hudB)
	var rowsB := gB.get_room_staff_rows("reception")
	var tech_hire_row := _find_menu_row(rowsB, "tech_hire")
	var cash_hire_row := _find_menu_row(rowsB, "cashier_hire")
	check(str(tech_hire_row.get("status", "")) == "Complet" and str(cash_hire_row.get("status", "")) == "Complet" and str(tech_hire_row.get("status", "")) != "Bloqué", "alertes : effectif complet annoncé sobrement (« Complet », plus « Bloqué »)")
	var hire_cards_ok := true
	var hire_alert_found := false
	for hire_key in ["tech_hire", "cashier_hire"]:
		hudB.room_tabs[hire_key].pressed.emit()
		staffB = _staff_box(hudB)
		var hire_card := staffB.find_child("Row_" + hire_key, true, false)
		if hire_card == null:
			hire_cards_ok = false
			continue
		var eff_lbl := hire_card.find_child("EffectifLabel", true, false) as Label
		var wage_lbl := hire_card.find_child("WageLabel", true, false) as Label
		var hire_btn := hire_card.find_child("EmployeeButton", true, false) as Button
		var act_lbl := hire_card.find_child("ActionLabel", true, false) as Label
		if eff_lbl == null or not eff_lbl.get_theme_color("font_color").is_equal_approx(GameHUD.C_PET_GOLD) or wage_lbl == null or not wage_lbl.get_theme_color("font_color").is_equal_approx(GameHUD.C_PET_GOLD) or hire_btn == null or not hire_btn.disabled or act_lbl == null or act_lbl.text != "COMPLET":
			hire_cards_ok = false
		if hire_card.find_child("AlertTriangle", true, false) != null:
			hire_alert_found = true
	var red_label_found := false
	for lbl_raw in staffB.find_children("*", "Label", true, false):
		if (lbl_raw as Label).get_theme_color("font_color").is_equal_approx(GameHUD.C_PET_RED_VIF):
			red_label_found = true
	check(hire_cards_ok and not hire_alert_found and not red_label_found and staffB.find_child("TotalLabel", true, false) == null, "alertes : cartes d'embauche au complet sans triangle rouge, effectif/salaires neutres, bouton « COMPLET »")
	hudB.queue_free()
	gB.delete_save_files()
	gB.queue_free()
	await process_frame

	# 7) Vrai blocage : promotion sans fonds (triangle orange) et grade max (sobre).
	var gC := TycoonGame.new()
	root.add_child(gC)
	gC.setup(5132)
	gC.start_fresh(false)
	gC.money = 100000.0
	gC.reputation = 100.0
	check(gC.upgrade_shop() and gC.purchase_workbench() and gC.hire_technician("tech_apprentice") and gC.hire_technician("tech_apprentice"), "alertes : 2 techniciens prêts pour blocage et grade max")
	var techs_c := gC.tech_employees()
	var expert_id := str(techs_c[0].get("id", ""))
	var blocked_id := str(techs_c[1].get("id", ""))
	check(gC.promote_technician("tech_technician", expert_id) and gC.promote_technician("tech_expert", expert_id), "alertes : premier technicien promu Expert")
	gC.money = 0.0
	var rowsC := _tech_staff_rows(gC)
	var maxed_row := _find_menu_row(rowsC, "tech_max_" + expert_id)
	var blocked_row := _find_menu_row(rowsC, "tech_promo_" + blocked_id)
	check(not maxed_row.is_empty() and bool(maxed_row.get("maxed", false)), "alertes : ligne de grade maximal identifiée")
	check(not blocked_row.is_empty() and not bool(blocked_row.get("can_act", true)) and str(blocked_row.get("reason", "")).contains("Fonds insuffisants"), "alertes : promotion sans fonds marquée bloquée pour la bonne raison (%s)" % str(blocked_row.get("reason", "")))
	var hudC := GameHUD.new()
	root.add_child(hudC)
	hudC.setup(gC, null)
	hudC.open_room("main_workshop" if gC.unlocked_rooms.has("main_workshop") else "reception")
	hudC.room_tabs["tech_max_" + expert_id].pressed.emit()
	await process_frame
	await process_frame
	var staffC := _staff_box(hudC)
	var maxed_card := staffC.find_child("Row_tech_max_" + expert_id, true, false) if staffC != null else null
	var maxed_ok := false
	if maxed_card != null:
		var maxed_btn := maxed_card.find_child("EmployeeButton", true, false) as Button
		var maxed_lbl := maxed_card.find_child("ActionLabel", true, false) as Label
		maxed_ok = maxed_card.find_child("AlertTriangle", true, false) == null and maxed_card.find_child("FireButton", true, false) != null and maxed_btn != null and maxed_btn.disabled and maxed_lbl != null and maxed_lbl.text == "GRADE MAX"
	hudC.room_tabs["tech_promo_" + blocked_id].pressed.emit()
	staffC = _staff_box(hudC)
	var blocked_card := staffC.find_child("Row_tech_promo_" + blocked_id, true, false)
	var blocked_ok := false
	if blocked_card != null:
		var blocked_tri := blocked_card.find_child("AlertTriangle", true, false)
		var blocked_btn_c := blocked_card.find_child("EmployeeButton", true, false) as Button
		var blocked_price_c := blocked_card.find_child("PriceLabel", true, false) as Label
		var tri_color_ok := false
		if blocked_tri != null and typeof(blocked_tri.get("color")) == TYPE_COLOR:
			tri_color_ok = Color(blocked_tri.get("color")).is_equal_approx(GameHUD.C_WARN)
		blocked_ok = tri_color_ok and blocked_btn_c != null and blocked_btn_c.disabled and blocked_price_c != null and blocked_price_c.text == "700 €" and blocked_price_c.visible
	check(maxed_ok, "alertes : carte grade maximal sans triangle, bouton « GRADE MAX » désactivé, licenciement disponible")
	check(blocked_ok, "alertes : promotion bloquée par les fonds = triangle orange C_WARN, bouton désactivé et prix 700 € visible")
	hudC.queue_free()
	gC.delete_save_files()
	gC.queue_free()
	await process_frame
	_clean_saves()

func _test_p0_hud_and_portrait() -> void:
	print("[2c] P0 HUD : toasts au-dessus, modale sauvegarde illisible, portrait desktop")
	check(MainScript.is_portrait_window_size(Vector2i(540, 960)) and MainScript.is_portrait_window_size(Vector2i(720, 1280)), "portrait desktop : 540×960 et 720×1280 acceptés")
	check(not MainScript.is_portrait_window_size(Vector2i(1280, 720)) and not MainScript.is_portrait_window_size(Vector2i(720, 1061)) and not MainScript.is_portrait_window_size(Vector2i(960, 540)), "portrait desktop : paysage 1280×720 et formats trop larges refusés")
	check(MainScript.portrait_window_target(Vector2i(1280, 720), Vector2i(1920, 1040)) == Vector2i(540, 960), "portrait desktop : cible 9:16 540×960 pour paysage sur écran 1920×1040")
	var small_target: Vector2i = MainScript.portrait_window_target(Vector2i(1280, 720), Vector2i(1366, 728))
	check(small_target.y <= 728 and small_target.x < small_target.y and MainScript.is_portrait_window_size(small_target), "portrait desktop : cible réduite pour petit écran (%s)" % str(small_target))
	check(not bool(ProjectSettings.get_setting("display/window/size/resizable", true)), "portrait desktop : fenêtre non redimensionnable librement")
	check(int(ProjectSettings.get_setting("display/window/handheld/orientation", 0)) == 1, "portrait desktop : orientation portrait déclarée dans le projet")

	var previous_path := TycoonGame.save_path
	var p0_path := "user://savegame_test_p0.json"
	TycoonGame.save_path = p0_path
	var cleaner := TycoonGame.new()
	cleaner.delete_save_files()
	cleaner.free()

	# Toasts construits en dernier et transparents aux clics.
	var g := TycoonGame.new()
	root.add_child(g)
	g.setup(920)
	g.start_fresh(false)
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.setup(g, null)
	await process_frame
	check(hud.toast_box.get_index() > hud.menu_panel.get_index() and hud.toast_box.get_index() > hud.room_panel.get_index() and hud.toast_box.get_index() > hud.daily_popup.get_index() and hud.toast_box.get_index() > hud.offline_popup.get_index() and hud.toast_box.get_index() > hud.save_warning_popup.get_index(), "toasts : placés après les menus, panneaux et modales dans le HUD")
	check(hud.toast_box.z_index > 0 and hud.toast_box.mouse_filter == Control.MOUSE_FILTER_IGNORE, "toasts : couche supérieure et conteneur transparent aux clics")
	hud._set_menu_open(true)
	await process_frame
	g._toast("Alerte visible au-dessus du menu", "warning")
	await process_frame
	var last_toast: Control = null
	if hud.toast_box.get_child_count() > 0:
		last_toast = hud.toast_box.get_child(hud.toast_box.get_child_count() - 1) as Control
	check(last_toast != null and last_toast.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.toast_box.visible and hud.menu_open and hud.menu_panel.visible, "toasts : toast créé pendant que le menu est ouvert, sans intercepter les clics")
	var alert_text := ""
	var toast_sb: StyleBoxFlat = null
	if last_toast != null:
		toast_sb = last_toast.get_theme_stylebox("panel") as StyleBoxFlat
		for raw in last_toast.find_children("*", "RichTextLabel", true, false):
			alert_text = (raw as RichTextLabel).get_parsed_text()
	check(last_toast != null and alert_text == "Alerte visible au-dessus du menu" and str(last_toast.get_meta("toast_kind", "")) == "warning" and str(last_toast.get_meta("toast_title", "")) == "ATTENTION" and toast_sb != null and toast_sb.bg_color == GameHUD.C_TOAST_BG and toast_sb.border_color == GameHUD.C_TOAST_AMBER and toast_sb.border_width_top == 3 and absf(last_toast.get_global_rect().get_center().x - hud.toast_box.get_global_rect().get_center().x) <= 1.0, "notifications : pastille capsule bleu nuit à liseré ambre, icône d'alerte et message, centrée")
	g.customers.append({"id": "smoke_lost", "name": "Alice", "place": {"kind": "seat", "index": 0}})
	g._lose_customer_at(g.customers.size() - 1)
	await process_frame
	var lost_pill: Control = null
	if hud.toast_box.get_child_count() > 0:
		lost_pill = hud.toast_box.get_child(hud.toast_box.get_child_count() - 1) as Control
	var lost_text := ""
	var lost_rtl: RichTextLabel = null
	if lost_pill != null:
		for raw in lost_pill.find_children("*", "RichTextLabel", true, false):
			lost_rtl = raw as RichTextLabel
			lost_text = lost_rtl.get_parsed_text()
	var lost_badge_ok := false
	if lost_pill != null and lost_pill.get_child_count() > 0 and lost_pill.get_child(0).get_child_count() > 0:
		lost_badge_ok = str(lost_pill.get_child(0).get_child(0).get("glyph_kind")) == "bang"
	var lost_ok: bool = lost_pill != null and str(lost_pill.get_meta("toast_title", "")) == "CLIENT PERDU" and lost_text.begins_with("Alice a perdu patience et quitte l'atelier") and lost_text.contains("(−%s rép.)." % g.fmt_num(TycoonEconomy.LOST_CUSTOMER_REP_PENALTY, 0)) and lost_rtl != null and lost_rtl.text.to_lower().contains(GameHUD.C_TOAST_NEG.to_html(false)) and lost_pill.get_meta("toast_tag_color") == GameHUD.C_TOAST_NEG and lost_badge_ok
	check(lost_ok, "notifications : perte d'un client = pastille ATTENTION « Alice a perdu patience et quitte l'atelier (−12 rép.). » avec pénalité corail")
	g._toast_card("AVIS CLIENT", "La réparation a pris trop de temps, je reste déçu.", "2,8/5", "warning")
	await process_frame
	var review_pill: Control = null
	if hud.toast_box.get_child_count() > 0:
		review_pill = hud.toast_box.get_child(hud.toast_box.get_child_count() - 1) as Control
	var review_ok: bool = review_pill != null and review_pill.get_meta("toast_tag_color") == GameHUD.C_TOAST_NEG
	if review_ok:
		var review_rtl := review_pill.find_children("*", "RichTextLabel", true, false)
		review_ok = review_rtl.size() == 1 and (review_rtl[0] as RichTextLabel).get_parsed_text().contains("(2,8/5).") and (review_rtl[0] as RichTextLabel).text.to_lower().contains(GameHUD.C_TOAST_NEG.to_html(false))
	check(review_ok, "notifications : note d'avis néfaste (2,8/5) en corail dans la pastille")
	for toast_i in 5:
		hud._on_toast("Notification empilée %d" % toast_i, "info")
	await process_frame
	await process_frame
	var tb_rect := hud.toast_box.get_global_rect()
	var tb_vp: Vector2 = root.get_visible_rect().size
	check(hud.toast_box.get_child_count() > 0 and hud.toast_box.get_child_count() <= 3, "notifications : pile limitée à 3 toasts visibles (%d)" % hud.toast_box.get_child_count())
	check(hud.toast_box.position.y >= 80.0 and hud.toast_box.position.y < 180.0 and tb_rect.position.x >= 0.0 and tb_rect.end.x <= tb_vp.x + 0.5 and absf(tb_rect.get_center().x - tb_vp.x * 0.5) <= 2.0 and tb_rect.size.x >= 260.0 and tb_rect.size.x <= tb_vp.x, "notifications : centrées en haut sous la barre supérieure, dans l'écran (%s / %s)" % [str(tb_rect), str(tb_vp)])
	hud._set_menu_open(false)
	await process_frame
	hud.queue_free()
	g.queue_free()
	await process_frame

	# Modale de sauvegarde illisible : mode sans copie de secours.
	var corrupt_text := "{ fichier principal illisible"
	var f := FileAccess.open(p0_path, FileAccess.WRITE)
	f.store_string(corrupt_text)
	f.close()
	var g2 := TycoonGame.new()
	root.add_child(g2)
	g2.setup(921)
	var hud2 := GameHUD.new()
	root.add_child(hud2)
	hud2.setup(g2, null)
	g2.boot()
	await process_frame
	await process_frame
	check(g2.save_recovery_mode() == "blocked" and hud2.save_warning_popup.visible and hud2.is_modal_open() and hud2.blocks_world_input(), "sauvegarde illisible : modale bloquante ouverte au démarrage")
	check(hud2.save_warning_body.text.contains("illisible") and hud2.save_warning_new_game_button.visible and hud2.save_warning_close_button.visible and not hud2.save_warning_backup_button.visible, "sauvegarde illisible : texte et deux choix explicites affichés")
	check(not g2.save_game() and FileAccess.get_file_as_string(p0_path) == corrupt_text, "sauvegarde illisible : original intact malgré demande d'écriture")
	var preserved_hud2 := hud2._save_warning_preserved_path
	check(preserved_hud2 != "" and FileAccess.file_exists(preserved_hud2), "sauvegarde illisible : copie conservée et transmise au HUD")
	hud2.save_warning_close_button.pressed.emit()
	await process_frame
	check(not hud2.save_warning_popup.visible and g2.save_recovery_mode() == "blocked" and FileAccess.get_file_as_string(p0_path) == corrupt_text, "sauvegarde illisible : fermer la modale ne lève pas la protection")
	hud2._open_save_warning_popup()
	await process_frame
	hud2.save_warning_new_game_button.pressed.emit()
	await process_frame
	check(not hud2.save_warning_popup.visible and g2.save_recovery_mode() == "" and not g2._save_locked_for_unreadable_save and not FileAccess.file_exists(preserved_hud2), "sauvegarde illisible : effacer et recommencer nettoie l'ancien fichier et déverrouille")
	check(g2.save_game(), "sauvegarde illisible : enregistrement réactivé après nouvelle partie explicite")
	hud2.queue_free()
	g2.delete_save_files()
	g2.queue_free()
	await process_frame

	# Modale de sauvegarde illisible : copie de secours chargée en mémoire.
	var maker := TycoonGame.new()
	maker.setup(922)
	maker.start_fresh(false)
	maker.money = 777.0
	maker.save_game()
	maker.money = 888.0
	maker.save_game()
	maker.free()
	var corrupt_backup := "{ principal abîmé avec secours"
	var f2 := FileAccess.open(p0_path, FileAccess.WRITE)
	f2.store_string(corrupt_backup)
	f2.close()
	var g3 := TycoonGame.new()
	root.add_child(g3)
	g3.setup(923)
	var hud3 := GameHUD.new()
	root.add_child(hud3)
	hud3.setup(g3, null)
	g3.boot()
	await process_frame
	await process_frame
	check(g3.save_recovery_mode() == "backup" and hud3.save_warning_popup.visible and hud3.save_warning_backup_button.visible and not hud3.save_warning_close_button.visible, "sauvegarde illisible + secours : modale avec usage explicite de la copie")
	check(FileAccess.get_file_as_string(p0_path) == corrupt_backup and not g3.save_game(), "sauvegarde illisible + secours : original intact avant accord")
	var preserved_hud3 := g3._unreadable_save_copy_path
	hud3.save_warning_backup_button.pressed.emit()
	await process_frame
	await process_frame
	check(not hud3.save_warning_popup.visible and g3.save_recovery_mode() == "" and not g3._save_locked_for_unreadable_save, "sauvegarde illisible + secours : clic explicite ferme la modale et déverrouille")
	check(int(g3._read_save_file(p0_path).get("save_version", 0)) == TycoonGame.SAVE_VERSION and absf(float(g3._read_save_file(p0_path).get("money", 0.0)) - 777.0) < 0.01, "sauvegarde illisible + secours : copie enregistrée après accord (777 €)")
	check(preserved_hud3 != "" and FileAccess.file_exists(preserved_hud3) and FileAccess.get_file_as_string(preserved_hud3) == corrupt_backup, "sauvegarde illisible + secours : copie de l'original conservée")
	hud3.queue_free()
	g3.delete_save_files()
	g3.queue_free()
	await process_frame

	# Échec d'enregistrement de la copie de secours : la modale reste utilisable et n'écrase rien.
	var maker3 := TycoonGame.new()
	maker3.setup(924)
	maker3.start_fresh(false)
	maker3.money = 555.0
	maker3.save_game()
	maker3.money = 666.0
	maker3.save_game()
	maker3.free()
	var corrupt_fail := "{ principal abîmé, secours en échec d'écriture"
	var f3 := FileAccess.open(p0_path, FileAccess.WRITE)
	f3.store_string(corrupt_fail)
	f3.close()
	var g4 := SaveFailingGame.new()
	root.add_child(g4)
	g4.setup(925)
	var hud4 := GameHUD.new()
	root.add_child(hud4)
	hud4.setup(g4, null)
	g4.boot()
	await process_frame
	await process_frame
	check(g4.save_recovery_mode() == "backup" and hud4.save_warning_popup.visible and hud4.save_warning_backup_button.visible, "échec acceptation secours : modale de récupération ouverte")
	hud4.save_warning_backup_button.pressed.emit()
	await process_frame
	check(hud4.save_warning_popup.visible and hud4.save_warning_body.text.contains("Impossible") and hud4.save_warning_close_button.visible and not hud4.save_warning_backup_button.visible, "échec acceptation secours : message d'erreur et fermeture proposée")
	check(g4._save_locked_for_unreadable_save and FileAccess.get_file_as_string(p0_path) == corrupt_fail, "échec acceptation secours : verrou maintenu et original intact")
	hud4.save_warning_close_button.pressed.emit()
	await process_frame
	check(not hud4.save_warning_popup.visible and g4.save_recovery_mode() == "backup" and FileAccess.get_file_as_string(p0_path) == corrupt_fail, "échec acceptation secours : le bouton fermer fonctionne et la protection reste active")
	hud4.queue_free()
	g4.delete_save_files()
	g4.queue_free()
	await process_frame
	TycoonGame.save_path = previous_path

func _test_save_io_failures_and_ops_validation() -> void:
	print("[2d] Sauvegarde : échec d'écriture réel, atomicité, ops et corruption")
	_clean_saves()
	var save_path := TycoonGame.save_path
	var blocker_abs := ProjectSettings.globalize_path(save_path + ".tmp")

	# 1) Échec réel d'écriture : le fichier .tmp est occupé par un dossier.
	var g := TycoonGame.new()
	g.setup(301)
	g.start_fresh(false)
	g.money = 1234.0
	check(g.save_game(), "échec écriture : sauvegarde initiale réussie")
	g.money = 2345.0
	check(g.save_game(), "échec écriture : deuxième sauvegarde (.bak créé)")
	var main_before := FileAccess.get_file_as_bytes(save_path)
	var bak_before := FileAccess.get_file_as_bytes(save_path + ".bak")
	DirAccess.make_dir_recursive_absolute(blocker_abs)
	g.money = 9999.0
	g._loaded_with_changes = true
	check(not g.save_game(), "échec écriture réel : save_game() retourne false si .tmp est un dossier")
	check(FileAccess.get_file_as_bytes(save_path) == main_before and FileAccess.get_file_as_bytes(save_path + ".bak") == bak_before, "échec écriture réel : principal et .bak intacts")
	check(not g.flush_loaded_changes() and g._loaded_with_changes, "flush_loaded_changes : false et changements encore en attente après échec")
	DirAccess.remove_absolute(blocker_abs)
	check(g.flush_loaded_changes() and not g._loaded_with_changes, "flush_loaded_changes : true et changements acquittés après succès")
	var flushed: Dictionary = g._read_save_file(save_path)
	check(int(flushed.get("save_version", 0)) == 3 and absf(float(flushed.get("money", 0.0)) - 9999.0) < 0.01, "flush_loaded_changes : fichier v3 écrit avec le nouvel état (9 999 €)")
	check(absf(float(g._read_save_file(save_path + ".bak").get("money", 0.0)) - 2345.0) < 0.01, "flush_loaded_changes : .bak contient l'état précédent (2 345 €)")
	_write_text(save_path, "marqueur sans réécriture")
	check(g.flush_loaded_changes() and FileAccess.get_file_as_string(save_path) == "marqueur sans réécriture", "flush_loaded_changes : sans changement, retourne true sans toucher au fichier")
	g.delete_save_files()
	g.free()

	# 2) Atomicité : remplacement du principal bloqué par un .restore.old occupé.
	_clean_saves()
	var ga := TycoonGame.new()
	ga.setup(302)
	ga.start_fresh(false)
	ga.money = 100.0
	ga.save_game()
	ga.money = 200.0
	ga.save_game()
	var main_atomic := FileAccess.get_file_as_bytes(save_path)
	var old_dir_rel := save_path + ".restore.old"
	var old_dir_abs := ProjectSettings.globalize_path(old_dir_rel)
	DirAccess.make_dir_recursive_absolute(old_dir_abs)
	_write_text(old_dir_rel.path_join("keep"), "x")
	ga.money = 300.0
	check(not ga.save_game(), "atomicité : remplacement refusé si .restore.old est occupé")
	check(FileAccess.get_file_as_bytes(save_path) == main_atomic, "atomicité : principal intact après refus de remplacement")
	check(not ga._read_save_file(save_path + ".bak").is_empty() and absf(float(ga._read_save_file(save_path + ".bak").get("money", 0.0)) - 200.0) < 0.01, "atomicité : .bak valide contient l'état précédent après refus")
	check(not FileAccess.file_exists(save_path + ".tmp") and FileAccess.file_exists(old_dir_rel.path_join("keep")), "atomicité : aucun .tmp résiduel, dossier bloquant intact")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(old_dir_rel.path_join("keep")))
	DirAccess.remove_absolute(old_dir_abs)
	check(ga.save_game() and absf(float(ga._read_save_file(save_path).get("money", 0.0)) - 300.0) < 0.01, "atomicité : sauvegarde réussie après libération")
	ga.delete_save_files()
	ga.free()

	# 2b) Échec de rotation .bak : sauvegarde annulée, principal et .bak intacts.
	_clean_saves()
	var gb := TycoonGame.new()
	gb.setup(313)
	gb.start_fresh(false)
	gb.money = 100.0
	gb.save_game()
	gb.money = 200.0
	gb.save_game()
	var gb_main := FileAccess.get_file_as_bytes(save_path)
	var gb_bak := FileAccess.get_file_as_bytes(save_path + ".bak")
	var bak_old_rel := save_path + ".bak.restore.old"
	var bak_old_abs := ProjectSettings.globalize_path(bak_old_rel)
	DirAccess.make_dir_recursive_absolute(bak_old_abs)
	_write_text(bak_old_rel.path_join("keep"), "x")
	gb.money = 300.0
	check(not gb.save_game(), "rotation .bak : sauvegarde annulée si .bak.restore.old est occupé")
	check(FileAccess.get_file_as_bytes(save_path) == gb_main and FileAccess.get_file_as_bytes(save_path + ".bak") == gb_bak, "rotation .bak : principal et .bak intacts après refus")
	check(not FileAccess.file_exists(save_path + ".tmp") and not FileAccess.file_exists(save_path + ".bak.tmp") and FileAccess.file_exists(bak_old_rel.path_join("keep")), "rotation .bak : aucun fichier temporaire résiduel")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(bak_old_rel.path_join("keep")))
	DirAccess.remove_absolute(bak_old_abs)
	check(gb.save_game() and absf(float(gb._read_save_file(save_path).get("money", 0.0)) - 300.0) < 0.01 and absf(float(gb._read_save_file(save_path + ".bak").get("money", 0.0)) - 200.0) < 0.01, "rotation .bak : sauvegarde réussie après libération (principal 300 €, .bak 200 €)")
	gb.delete_save_files()
	gb.free()

	# 3) Migration : échec réel d'écriture au démarrage → original restauré et verrouillé.
	_clean_saves()
	var legacy_bytes := JSON.stringify(_make_legacy_v2(4444.0), "\t").to_utf8_buffer()
	var f_legacy := FileAccess.open(save_path, FileAccess.WRITE)
	f_legacy.store_buffer(legacy_bytes)
	f_legacy.close()
	DirAccess.make_dir_recursive_absolute(blocker_abs)
	var mig_fail := TycoonGame.new()
	mig_fail.setup(303)
	mig_fail.boot()
	check(FileAccess.get_file_as_bytes(save_path) == legacy_bytes, "migration échec écriture réel : original v2 restauré à l'identique")
	check(mig_fail._save_locked_for_failed_migration and not mig_fail.save_game(), "migration échec écriture réel : sauvegarde verrouillée après restauration")
	check(absf(mig_fail.money - 750.0) < 0.01 and mig_fail.get_migration_backups().size() == 1, "migration échec écriture réel : partie neuve et copie horodatée conservée")
	check(not FileAccess.file_exists(save_path + ".restore.tmp") and not FileAccess.file_exists(save_path + ".restore.old"), "migration échec écriture réel : aucun résidu de restauration")
	DirAccess.remove_absolute(blocker_abs)
	mig_fail.delete_save_files()
	mig_fail.free()

	# 3b) Migration : échec au remplacement final après rotation .bak → original restauré depuis la copie horodatée.
	_clean_saves()
	var f_mig_rep := FileAccess.open(save_path, FileAccess.WRITE)
	f_mig_rep.store_buffer(legacy_bytes)
	f_mig_rep.close()
	var mig_rep := MainReplaceFailingGame.new()
	mig_rep.setup(314)
	mig_rep.boot()
	check(FileAccess.get_file_as_bytes(save_path) == legacy_bytes, "migration échec remplacement final : original v2 restauré")
	check(mig_rep._save_locked_for_failed_migration and not mig_rep.save_game() and absf(mig_rep.money - 750.0) < 0.01, "migration échec remplacement final : partie neuve et sauvegarde verrouillée")
	check(mig_rep.get_migration_backups().size() == 1 and FileAccess.get_file_as_bytes(save_path + ".bak") == legacy_bytes, "migration échec remplacement final : copie horodatée et .bak v2 conservés")
	check(not FileAccess.file_exists(save_path + ".tmp") and not FileAccess.file_exists(save_path + ".restore.tmp") and not FileAccess.file_exists(save_path + ".restore.old") and not FileAccess.file_exists(save_path + ".bak.restore.old"), "migration échec remplacement final : aucun résidu .tmp/.restore")
	mig_rep.delete_save_files()
	mig_rep.free()

	# 4) Migration : flush_loaded_changes retourne false et protège l'original en cas d'échec.
	_clean_saves()
	var f_legacy2 := FileAccess.open(save_path, FileAccess.WRITE)
	f_legacy2.store_buffer(legacy_bytes)
	f_legacy2.close()
	var mig_direct := TycoonGame.new()
	mig_direct.setup(304)
	check(mig_direct.load_game(), "migration flush : chargement v2 réussi")
	DirAccess.make_dir_recursive_absolute(blocker_abs)
	check(not mig_direct.flush_loaded_changes() and mig_direct._save_locked_for_failed_migration, "migration flush_loaded_changes : false et verrou après échec d'écriture")
	check(FileAccess.get_file_as_bytes(save_path) == legacy_bytes, "migration flush_loaded_changes : original v2 restauré")
	DirAccess.remove_absolute(blocker_abs)
	mig_direct.delete_save_files()
	mig_direct.free()

	# 5) Migration : si la copie horodatée manque, le .bak valide restaure le principal.
	_clean_saves()
	var fallback_bytes := JSON.stringify(_make_legacy_v2(5555.0), "\t").to_utf8_buffer()
	var f_fb_main := FileAccess.open(save_path, FileAccess.WRITE)
	f_fb_main.store_buffer(fallback_bytes)
	f_fb_main.close()
	var f_fb_bak := FileAccess.open(save_path + ".bak", FileAccess.WRITE)
	f_fb_bak.store_buffer(fallback_bytes)
	f_fb_bak.close()
	var mig_bak := CatastrophicWriteFailureGame.new()
	mig_bak.setup(305)
	check(mig_bak.load_game(), "migration repli .bak : chargement v2 initial")
	var bak_copies := mig_bak.get_migration_backups()
	check(bak_copies.size() == 1, "migration repli .bak : copie horodatée initiale créée")
	if not bak_copies.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(str(bak_copies[0])))
	check(not mig_bak.flush_loaded_changes(), "migration repli .bak : échec d'écriture signalé par flush_loaded_changes")
	check(FileAccess.get_file_as_bytes(save_path) == fallback_bytes and FileAccess.get_file_as_bytes(save_path + ".bak") == fallback_bytes, "migration repli .bak : principal restauré depuis le .bak valide")
	check(mig_bak._save_locked_for_failed_migration and mig_bak.get_migration_backups().is_empty(), "migration repli .bak : sauvegarde verrouillée après restauration")
	mig_bak.delete_save_files()
	mig_bak.free()

	# 6) Validation ops : types, bornes et historique d'avis.
	_clean_saves()
	var probe := TycoonGame.new()
	probe.setup(306)
	probe.start_fresh(false)
	probe.money = 640.0
	check(probe.save_game(), "ops : sauvegarde valide témoin")
	var valid_data: Dictionary = probe._read_save_file(save_path)
	check(not valid_data.is_empty() and probe._is_valid_ops(valid_data.get("ops", {})), "ops : compteurs par défaut valides")
	var bad_ops_cases := [
		["satisfaction hors borne", {"satisfaction": 1.5}],
		["satisfaction texte", {"satisfaction": "bonne"}],
		["avis négatifs", {"reviews_received": -1}],
		["avis non entier", {"reviews_received": 1.5}],
		["garantie négative", {"pending_warranty": -2}],
		["garantie non entière", {"pending_warranty": 1.5}],
		["délai garantie négatif", {"warranty_timer": -0.5}],
		["délai garantie texte", {"warranty_timer": "vite"}],
		["historique non tableau", {"review_history": "invalide"}],
		["note avis hors borne", {"review_history": [{"rating": 9.0, "text": "x"}]}],
		["note avis texte", {"review_history": [{"rating": "5", "text": "x"}]}],
		["texte avis non chaîne", {"review_history": [{"rating": 4.0, "text": 12}]}],
		["catégorie avis non chaîne", {"review_history": [{"rating": 4.0, "text": "ok", "category": 3}]}],
		["ops non dictionnaire", "invalide"],
	]
	for case in bad_ops_cases:
		var bad_data: Dictionary = valid_data.duplicate(true)
		if typeof(case[1]) == TYPE_DICTIONARY:
			var patch: Dictionary = case[1]
			for key in patch.keys():
				bad_data["ops"][key] = patch[key]
		else:
			bad_data["ops"] = case[1]
		_write_text(save_path, JSON.stringify(bad_data))
		check(probe._read_save_file(save_path).is_empty(), "ops : rejeté (%s)" % str(case[0]))
	var long_history: Array = []
	for i in 31:
		long_history.append({"rating": 4.0, "text": "ok", "category": "Test", "device_id": "dev"})
	var long_data: Dictionary = valid_data.duplicate(true)
	long_data["ops"]["review_history"] = long_history
	_write_text(save_path, JSON.stringify(long_data))
	check(probe._read_save_file(save_path).is_empty(), "ops : historique de plus de 30 avis rejeté")
	var future_data: Dictionary = valid_data.duplicate(true)
	future_data["save_version"] = 99
	_write_text(save_path, JSON.stringify(future_data))
	check(probe._read_save_file(save_path).is_empty(), "corruption : version future rejetée")
	var negative_data: Dictionary = valid_data.duplicate(true)
	negative_data["save_version"] = 0
	_write_text(save_path, JSON.stringify(negative_data))
	check(probe._read_save_file(save_path).is_empty(), "corruption : version nulle rejetée")
	var fractional_data: Dictionary = valid_data.duplicate(true)
	fractional_data["save_version"] = 2.9
	_write_text(save_path, JSON.stringify(fractional_data))
	check(probe._read_save_file(save_path).is_empty(), "corruption : version fractionnaire rejetée")
	var float_version_data: Dictionary = valid_data.duplicate(true)
	float_version_data["save_version"] = 3.0
	_write_text(save_path, JSON.stringify(float_version_data))
	check(not probe._read_save_file(save_path).is_empty(), "validation : version entière 3.0 acceptée")
	_write_text(save_path, "{ json tronqué")
	check(probe._read_save_file(save_path).is_empty(), "corruption : JSON tronqué rejeté")
	_write_text(save_path, "[]")
	check(probe._read_save_file(save_path).is_empty(), "corruption : racine non dictionnaire rejetée")
	probe.free()

	# 7) ops absents (ancienne sauvegarde) : valeurs par défaut ; anciens champs ops ignorés.
	_clean_saves()
	var no_ops: Dictionary = valid_data.duplicate(true)
	no_ops.erase("ops")
	_write_text(save_path, JSON.stringify(no_ops))
	var defaults_probe := TycoonGame.new()
	defaults_probe.setup(307)
	check(defaults_probe.load_game() and defaults_probe.ops.size() == 5 and is_equal_approx(float(defaults_probe.ops.satisfaction), 0.72) and int(defaults_probe.ops.reviews_received) == 0 and (defaults_probe.ops.review_history as Array).is_empty(), "ops absents : sauvegarde acceptée avec les valeurs par défaut")
	defaults_probe.free()
	_clean_saves()
	var legacy_ops_data: Dictionary = valid_data.duplicate(true)
	legacy_ops_data["ops"] = {"satisfaction": 0.6, "reviews_received": 3, "review_history": [], "pending_warranty": 1, "warranty_timer": 20.0, "warranty_claims": 7, "quality_score": 0.9, "objective_cycle": 4}
	_write_text(save_path, JSON.stringify(legacy_ops_data))
	var ops_probe := TycoonGame.new()
	ops_probe.setup(308)
	check(ops_probe.load_game() and ops_probe.ops.size() == 5 and not ops_probe.ops.has("warranty_claims") and not ops_probe.ops.has("quality_score") and int(ops_probe.ops.reviews_received) == 3 and is_equal_approx(float(ops_probe.ops.satisfaction), 0.6), "ops : anciens champs ignorés, compteurs actuels conservés")
	check(ops_probe.save_game() and ops_probe._read_save_file(save_path).get("ops", {}).size() == 5, "ops : sauvegarde réécrite avec les 5 compteurs actuels")
	ops_probe.delete_save_files()
	ops_probe.free()

	# 8) Corruption ciblée des ops : repli sur .bak sain, ou préservation d'un .bak corrompu.
	_clean_saves()
	var maker := TycoonGame.new()
	maker.setup(309)
	maker.start_fresh(false)
	maker.money = 600.0
	maker.save_game()
	maker.money = 700.0
	maker.save_game()
	maker.free()
	var corrupt_ops_data: Dictionary = _read_save_json(save_path)
	corrupt_ops_data["ops"]["satisfaction"] = 1.9
	_write_text(save_path, JSON.stringify(corrupt_ops_data))
	var corrupt_ops_bytes := FileAccess.get_file_as_bytes(save_path)
	var recovered := TycoonGame.new()
	recovered.setup(310)
	recovered.boot()
	check(recovered.save_recovery_mode() == "backup" and absf(recovered.money - 600.0) < 0.01, "corruption ops : principal rejeté et copie .bak chargée (600 €)")
	check(FileAccess.get_file_as_bytes(save_path) == corrupt_ops_bytes and not recovered.save_game(), "corruption ops : original illisible conservé avant accord")
	check(recovered.accept_save_recovery() and not recovered._read_save_file(save_path).is_empty() and int(recovered._read_save_file(save_path).get("save_version", 0)) == 3, "corruption ops : copie acceptée réécrite en v3 valide")
	recovered.delete_save_files()
	recovered.free()

	_clean_saves()
	var maker_bak := TycoonGame.new()
	maker_bak.setup(311)
	maker_bak.start_fresh(false)
	maker_bak.money = 800.0
	maker_bak.save_game()
	maker_bak.money = 900.0
	maker_bak.save_game()
	maker_bak.free()
	var corrupt_bak_data: Dictionary = _read_save_json(save_path)
	corrupt_bak_data["ops"]["review_history"] = [{"rating": 42.0, "text": "invalide"}]
	_write_text(save_path + ".bak", JSON.stringify(corrupt_bak_data))
	var corrupt_bak_bytes := FileAccess.get_file_as_bytes(save_path + ".bak")
	var bak_probe := TycoonGame.new()
	bak_probe.setup(312)
	bak_probe.boot()
	check(bak_probe.save_recovery_mode() == "" and absf(bak_probe.money - 900.0) < 0.01, "corruption ops .bak : principal sain chargé sans verrouillage (900 €)")
	var ops_bak_copy := bak_probe._unreadable_save_copy_path
	check(ops_bak_copy != "" and FileAccess.file_exists(ops_bak_copy) and FileAccess.get_file_as_bytes(ops_bak_copy) == corrupt_bak_bytes, "corruption ops .bak : copie exacte conservée avant remplacement")
	check(bak_probe.save_game() and not bak_probe._read_save_file(save_path + ".bak").is_empty(), "corruption ops .bak : .bak remplacé par une sauvegarde valide")
	bak_probe.delete_save_files()
	bak_probe.free()
	_clean_saves()

func _read_save_json(path: String) -> Dictionary:
	## Lecture JSON brute volontaire (sans validation) pour fabriquer un fichier corrompu ciblé.
	var raw = JSON.parse_string(FileAccess.get_file_as_string(path))
	return raw if typeof(raw) == TYPE_DICTIONARY else {}

func _test_progression_and_actions() -> void:
	print("[3] Progression, achats, contrats, météo")
	var g := TycoonGame.new()
	g.setup(202)
	g.start_fresh(false)
	_clean_saves()
	check(TestHelpers.add_full_money(g), "outil de test : argent")
	check(TestHelpers.add_full_reputation(g), "outil de test : réputation")
	check(not g.unlock_room("storage"), "Réserve verrouillée avant amélioration de la boutique")
	check(g.upgrade_shop(), "amélioration boutique → Petit Atelier")
	check(g.shop_level_index == 1, "niveau de boutique = 1")
	check(not g.unlock_room("storage"), "Réserve verrouillée au niveau Petit Atelier")
	check(g.unlocked_rooms.has("reception") and not g.unlocked_rooms.has("main_workshop"), "l'Accueil est construit d'origine, l'Atelier reste à construire")
	check(g.unlock_room("main_workshop"), "l'Atelier est la première pièce à construire")
	check(g.unlocked_rooms.has("main_workshop") and g.room_items.get("main_workshop", {}).has("workbench"), "Atelier construit avec son établi")
	check(g.upgrade_shop(), "amélioration boutique → Atelier Moderne")
	g.xp = 100
	g.level = g.level_from_xp(g.xp)
	check(g.unlock_room("storage"), "déblocage de la Réserve (boutique 3, réputation, niveau 2)")
	check(g.unlocked_rooms.has("storage"), "Réserve débloquée")
	check(g.purchase_room_item("storage"), "achat de la première installation de la Réserve")
	check(g.room_items.get("storage", {}).has("storage_shelves"), "étagères de stockage installées (achat unique)")
	check(not g.purchase_room_item("storage", "storage_shelves"), "module déjà installé : deuxième achat refusé")
	var benches_before := g.bench_levels.size()
	check(g.purchase_workbench(), "achat d'un nouvel établi (bench_2)")
	check(g.bench_levels.size() == benches_before + 1 and g.bench_levels.has("bench_2"), "bench_2 présent")
	check(g.hire_technician("tech_apprentice"), "embauche d'un Apprenti")
	check(g.hired_tech_count() == 1, "1 technicien embauché")
	var promo_emp: Dictionary = g.tech_employees()[0]
	check(g.promote_technician("tech_technician", str(promo_emp.id)), "promotion de l'Apprenti en Technicien")
	check(str(promo_emp.name) == "Technicien" and is_equal_approx(float(promo_emp.speed), 1.0) and is_equal_approx(float(promo_emp.quality), 1.0) and is_equal_approx(float(promo_emp.daily_wage), 30.0), "promotion : statistiques du grade Technicien appliquées")
	check(g.promote_technician("tech_expert", str(promo_emp.id)) and is_equal_approx(float(promo_emp.speed), 1.25) and is_equal_approx(float(promo_emp.quality), 1.15) and is_equal_approx(float(promo_emp.daily_wage), 48.0), "promotion : grade Expert (vitesse ×1,25, qualité ×1,15, 48 €/min)")
	check(is_equal_approx(g.employee_quality_bonus(0.85), -0.03) and is_equal_approx(g.employee_quality_bonus(1.0), 0.0) and is_equal_approx(g.employee_quality_bonus(1.15), 0.03), "qualité : Apprenti -3 %, Technicien normal, Expert +3 %")
	check(not g.promote_technician("tech_expert", str(promo_emp.id)), "grade maximal : promotion supplémentaire refusée")
	check(not g.bench_staff.values().has(TycoonGame.FREE_AGENT), "le gérant gratuit est remplacé par le technicien")
	check(g.upgrade_workbench("bench_1") and g.bench_tier_index("bench_1") == 1, "établi 1 amélioré au palier Pro")
	check(g.upgrade_workbench("bench_1") and g.bench_tier_index("bench_1") == 2, "établi 1 amélioré au palier Expert")
	check(not g.upgrade_workbench("bench_1"), "établi au palier maximum : amélioration refusée")
	check(g.complete_training("training_android"), "Formation Smartphones suivie")
	check(not g.complete_training("training_tablette") or g.completed_trainings.has("training_tablette"), "Formation Tablettes suivie si les prérequis sont remplis")
	check(not g.complete_training("training_android"), "formation déjà validée : deuxième achat refusé")
	check(g.purchase_tool("tool_screwdriver"), "achat du tournevis de précision")
	check(g.purchase_tool("tool_multimeter"), "achat du multimètre")
	check(not g.purchase_tool("tool_solder"), "outil inconnu refusé")
	check(g.is_category_unlocked("Tablette") and not g.is_category_unlocked("TV"), "catégories débloquées par formation et outils")
	# Contrat : seule mission, récompenses argent + réputation + XP.
	g.money = 50000.0
	g.reputation = 500.0
	g.xp = 100
	g.level = g.level_from_xp(g.xp)
	var before_ct_money := g.money
	var before_ct_rep := g.reputation
	var before_ct_xp := g.xp
	check(g.start_contract("contract_start"), "contrat « Premiers pas » activé")
	check(not g.start_contract("contract_gamers"), "prérequis manquants : contrat Tournoi de consoles refusé")
	for i in 10:
		g._report_contract_progress("Smartphone")
	check(g.contracts_completed.has("contract_start"), "contrat terminé après 10 réparations")
	check(not g.contracts_active.has("contract_start"), "contrat retiré des actifs")
	check(absf((g.money - before_ct_money) - 600.0) < 0.01, "contrat : récompense +600 €")
	check(absf((g.reputation - before_ct_rep) - 60.0) < 0.01, "contrat : récompense +60 réputation")
	check(g.xp - before_ct_xp == 80, "contrat : récompense +80 XP")
	# Nettoyage d'un checkout orphelin (appareil inconnu)
	var orphan := {"id": "cust_orphan", "name": "Test", "arrived": true, "checkout_pending": true, "checkout_ready": true, "checkout_timer": 0.0, "intake_complete": true, "device_ids": [], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0}
	g.customers.append(orphan)
	g.bench_completed["bench_2"] = {"job_id": "job_x", "customer_id": "cust_orphan", "device_id": "Inconnu", "base_time": 1.0, "remaining": 1.0, "price": 10.0, "quoted": 10.0}
	g._cleanup_loaded_jobs()
	check(g.bench_completed.get("bench_2") == null, "job terminé avec appareil inconnu nettoyé")
	check(not bool(orphan.get("checkout_pending", false)), "client en checkout orphelin libéré")
	g.customers.erase(orphan)
	# Une réparation sans prix ni devis récupère le prix de l'appareil.
	var price_cust := {"id": "cust_price", "name": "Test Prix", "arrived": true, "checkout_pending": false, "checkout_ready": false, "checkout_timer": 0.0, "intake_complete": true, "device_ids": [], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0}
	g.customers.append(price_cust)
	var dev_price := float(g.c.devices[0].price)
	g.bench_jobs["bench_1"] = {"job_id": "job_price", "customer_id": "cust_price", "device_id": str(g.c.devices[0].id), "base_time": 10.0, "remaining": 5.0}
	g._cleanup_loaded_jobs()
	check(absf(float(g.bench_jobs["bench_1"].get("price", 0.0)) - dev_price) < 0.01 and absf(float(g.bench_jobs["bench_1"].get("quoted", 0.0)) - dev_price) < 0.01, "réparation sans prix : prix de l'appareil rétabli")
	g.bench_jobs["bench_1"] = null
	g.customers.erase(price_cust)
	check(g.set_time_of_day("night") and g.time_of_day == "night", "passage en nuit")
	check(not g.set_time_of_day("invalid"), "mode d'heure invalide refusé")
	check(g.set_weather(TycoonGame.WEATHER_RAIN) and g.weather == TycoonGame.WEATHER_RAIN, "passage en pluie")
	check(g.set_weather(TycoonGame.WEATHER_FOG) and g.weather == TycoonGame.WEATHER_FOG, "passage en brouillard (état exclusif)")
	check(g.set_weather(TycoonGame.WEATHER_STORM) and g.weather == TycoonGame.WEATHER_STORM, "passage en orage")
	check(g.set_weather(TycoonGame.WEATHER_CLEAR) and g.weather == TycoonGame.WEATHER_CLEAR, "retour au temps clair")
	check(not g.set_weather("invalid") and g.weather == TycoonGame.WEATHER_CLEAR, "météo invalide refusée")
	var weather_rows: Array = g.get_menu_rows("system").filter(func(r): return typeof(r) == TYPE_DICTIONARY and str((r as Dictionary).get("key", "")).begins_with("sys_") and not ["sys_auto", "sys_day", "sys_dusk", "sys_night"].has(str((r as Dictionary).get("key", ""))))
	check(weather_rows.size() == 4 and str(weather_rows[0].key) == "sys_clear" and str(weather_rows[3].key) == "sys_storm", "menu SYSTÈME : 4 météos exclusives (clair, pluie, brouillard, orage)")
	var emp_rows: Array = _staff_rows_all(g)
	check(emp_rows.size() > 5 and g.get_menu_rows("employees").is_empty(), "personnel des pièces riche après embauche (%d lignes), plus d'onglet employés" % emp_rows.size())
	var contract_rows: Array = g.get_menu_rows("contracts")
	check(contract_rows.size() >= 2, "onglet contrats non vide")
	check(g.contract_by_id("contract_prestige").req.has("tool_micro_lab"), "contrat Prestige : prérequis Atelier micro")
	check(g.contract_by_id("contract_tablets").req.has("training_tablette"), "contrat École connectée : prérequis Formation Tablettes")
	# Garantie : un avis très bas doit déclencher un retour sous garantie.
	var w := TycoonGame.new()
	w.setup(404)
	w.start_fresh(false)
	var dev0: Dictionary = w.c.devices[0]
	w._report_repair_operations(dev0, 0.80, 0.0, str(dev0.id))
	check(int(w.ops.pending_warranty) == 1, "avis très bas : retour sous garantie déclenché")
	var w2 := TycoonGame.new()
	w2.setup(405)
	w2.start_fresh(false)
	w2._report_repair_operations(dev0, 1.15, 1.0, str(dev0.id))
	check(int(w2.ops.pending_warranty) == 0, "bonne réparation : aucun retour sous garantie")
	w.free()
	w2.free()
	var w3 := TycoonGame.new()
	w3.setup(406)
	w3.start_fresh(false)
	w3.ops.pending_warranty = 1
	w3.ops.warranty_timer = 1.0
	var w3_rep := w3.reputation
	w3.tick(0.5)
	var w3_pending_mid := int(w3.ops.pending_warranty)
	w3.tick(0.6)
	check(w3_pending_mid == 1 and int(w3.ops.pending_warranty) == 0 and w3.reputation < w3_rep and float(w3.ops.warranty_timer) <= 0.0, "garantie : le tick résout le retour à la fin du délai")
	w3.free()
	# Un technicien licencié libère sa réparation en cours (reprise possible par un autre établi).
	var tech_emp := g.employee_by_id(str(promo_emp.id))
	var tech_bench := g._assigned_bench_of(str(promo_emp.id))
	g.bench_jobs[tech_bench] = {"job_id": "job_fire", "customer_id": "cust_fire", "device_id": str(g.c.devices[0].id), "base_time": 10.0, "remaining": 5.0, "price": 10.0, "quoted": 10.0, "material_cost": 0.0}
	g._fire_employee(tech_emp, "test")
	check(g.bench_jobs.get(tech_bench) == null, "technicien licencié : réparation en cours libérée")
	# Bonus téléphone du rôle caissier pris en compte.
	g.hire_cashier("cashier_host")
	var cash_id := str(g.cashier_employees()[0].id)
	check(g.promote_cashier("cashier_receptionist", cash_id) and g.phone_bonus() >= 0.15, "bonus téléphone du Réceptionniste appliqué")
	check(is_equal_approx(g.phone_bonus(), 0.15), "bonus téléphone unique (pas de cumul qui se chevauche)")
	g.delete_save_files()
	g.free()

func _test_audit_regressions() -> void:
	print("[3c] Garde-fous (hors ligne, caisse)")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(77)
	g.start_fresh(false)
	check(not g.apply_offline_progress(Time.get_unix_time_from_system() - 20.0), "hors ligne : 20 s ignorées")
	var g_off := TycoonGame.new()
	g_off.setup(31)
	g_off.start_fresh(false)
	check(not g_off.apply_offline_progress(Time.get_unix_time_from_system() - 45.0), "hors ligne : 45 s sans réparation complète ne donnent rien")
	check(g_off.apply_offline_progress(Time.get_unix_time_from_system() - 90.0) and int(g_off.last_offline_summary.repairs) == 1, "hors ligne : 90 s avec 1 établi donnent 1 réparation")
	g_off.free()
	var g_cap := TycoonGame.new()
	g_cap.setup(32)
	g_cap.start_fresh(false)
	check(g_cap.apply_offline_progress(Time.get_unix_time_from_system() - 36000.0) and int(g_cap.last_offline_summary.repairs) == 120, "hors ligne : plafond de 120 réparations")
	g_cap.free()
	# Établi en attente de caisse : pas de nouvelle réparation (pas d'écrasement du job terminé).
	TestHelpers.add_full_money(g)
	g.hire_cashier("cashier_host")
	g.customers.clear()
	var dev_id := str(g.c.devices[0].id)
	var cust_a := {"id": "cust_a", "name": "A", "arrived": true, "is_in_intake": false, "intake_complete": true, "checkout_pending": false, "device_ids": [dev_id], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0, "budget": 1.0, "rep_mult": 1.0, "patience_mult": 1.0}
	g.customers.append(cust_a)
	g.bench_jobs["bench_1"] = {"job_id": "job_g1", "customer_id": "cust_a", "device_id": dev_id, "base_time": 10.0, "remaining": 0.5, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "in_progress"}
	g._complete_repair("bench_1")
	g.customers.append({"id": "cust_b", "name": "B", "arrived": true, "is_in_intake": false, "intake_complete": true, "checkout_pending": false, "device_ids": [dev_id], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0, "budget": 1.0, "rep_mult": 1.0, "patience_mult": 1.0})
	check(not g._try_auto_assign("bench_1") and g.bench_completed.get("bench_1") != null and g.bench_jobs.get("bench_1") == null, "établi en attente de caisse : pas de nouvelle réparation")
	g.delete_save_files()
	g.free()

func _simulate_cashier_income(seed_value: int, with_cashier: bool) -> Dictionary:
	## 6 min de simulation pure avec 3 techniciens, avec ou sans caissier (même graine).
	var g := TycoonGame.new()
	g.setup(seed_value)
	g.start_fresh(false)
	g.rng.seed = seed_value
	TestHelpers.add_full_money(g)
	TestHelpers.add_full_reputation(g)
	g.upgrade_shop()
	g.purchase_workbench()
	g.purchase_workbench()
	for i in 3:
		g.hire_technician("tech_apprentice")
	if with_cashier:
		g.hire_cashier("cashier_host")
	var paid := [0.0, 0]
	g.repair_paid.connect(func(_base, price, _rep, _xp, _cust, _dev):
		paid[0] += float(price)
		paid[1] += 1)
	for i in int(6.0 * 60.0 / 0.1):
		g.tick(0.1)
	var result := {"net": paid[0], "repairs": paid[1], "wages": g.total_wages(), "cashiers": g.hired_cashier_count()}
	g.delete_save_files()
	g.free()
	return result

func _test_gameplay_fixes() -> void:
	print("[3e] Correctifs gameplay : caissier, salaires, places, revenu du jour, contrats hors ligne")
	_clean_saves()
	# 1) Un caissier ne fait plus baisser le revenu : les techniciens libres aident toujours à l'accueil.
	var no_cashier := _simulate_cashier_income(7001, false)
	var with_cashier := _simulate_cashier_income(7001, true)
	check(int(no_cashier.repairs) >= 10 and int(with_cashier.repairs) >= int(no_cashier.repairs), "caissier : 3 techniciens servent autant avec ou sans caissier (%d → %d réparations)" % [int(no_cashier.repairs), int(with_cashier.repairs)])
	check(float(with_cashier.net) >= float(no_cashier.net) * 0.98, "caissier : revenu net maintenu (%.0f € sans, %.0f € avec)" % [float(no_cashier.net), float(with_cashier.net)])
	# 2) Salaires impayés : on licencie le plus cher et on paie les restants.
	var g := TycoonGame.new()
	g.setup(7101)
	g.start_fresh(false)
	TestHelpers.add_full_money(g)
	TestHelpers.add_full_reputation(g)
	g.upgrade_shop()
	g.purchase_workbench()
	check(g.hire_technician("tech_apprentice") and g.hire_technician("tech_apprentice"), "salaires : deux techniciens embauchés")
	var promoted_id := str(g.employees[1].id)
	check(g.promote_technician("tech_technician", promoted_id) and absf(g.total_wages() - 48.0) < 0.01, "salaires : un technicien promu (masse salariale %.0f €)" % g.total_wages())
	g.money = 25.0
	g._pay_salaries()
	check(g.employees.size() == 1 and str(g.employees[0].role_id) == "tech_apprentice" and absf(g.money - 7.0) < 0.01, "salaires : le plus cher licencié puis le restant payé (25 € → %.0f €, %d employé)" % [g.money, g.employees.size()])
	g.money = 5.0
	g._pay_salaries()
	check(g.employees.is_empty() and int(g.hired_tech_count()) == 0 and str(g.bench_staff.get("bench_1", "")) == TycoonGame.FREE_AGENT and absf(g.money - 5.0) < 0.01, "salaires : sans argent pour le dernier, personne n'est payé et il est licencié")
	g.delete_save_files()
	g.free()
	# 3) Places clients dupliquées : réattribuées à des places uniques.
	var gp := TycoonGame.new()
	gp.setup(7102)
	gp.start_fresh(false)
	gp.customers.clear()
	var dev_id := str(gp.c.devices[0].id)
	for i in 3:
		var cp := _make_test_customer("place_%d" % i, dev_id)
		cp.arrived = false
		cp.place = {"kind": "seat", "index": 0}
		gp.customers.append(cp)
	gp._normalize_customer_places()
	var seen_places: Dictionary = {}
	for cp in gp.customers:
		seen_places[gp._place_key(str(cp.place.kind), int(cp.place.index))] = true
	check(seen_places.size() == 3, "places clients : 3 doublons répartis sur 3 places uniques (%d)" % seen_places.size())
	gp.delete_save_files()
	gp.free()
	# 4) Revenu du jour : jour local, sauvegardé et restauré, remis à zéro si la sauvegarde date d'hier.
	var gd := TycoonGame.new()
	gd.setup(7103)
	gd.start_fresh(false)
	gd.day_income = 0.0
	gd.day_income_day = gd._today_number()
	gd._add_money_no_notify(120.0)
	gd._add_money_no_notify(-45.0)
	var today_local := gd._today_number()
	var local_date_str := Time.get_date_string_from_system()
	var expected_local_day := int(floor(float(Time.get_unix_time_from_datetime_string(local_date_str + "T00:00:00")) / TycoonGame.DAY_SECONDS))
	check(today_local == expected_local_day and gd.day_income_is_current(), "revenu du jour : jour calculé sur le calendrier local")
	check(is_equal_approx(gd.current_day_income(), 75.0) and gd.save_game(), "revenu du jour : 75 € nets enregistrés")
	var gd2 := TycoonGame.new()
	gd2.setup(7104)
	check(gd2.load_game() and is_equal_approx(gd2.day_income, 75.0) and gd2.day_income_day == today_local, "revenu du jour : restauré au chargement (%.0f €)" % gd2.day_income)
	var saved := gd._read_save_file(TycoonGame.save_path)
	saved["day_income"] = 999.0
	saved["day_income_day"] = today_local - 1
	var fw := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	fw.store_string(JSON.stringify(saved))
	fw.close()
	var gd3 := TycoonGame.new()
	gd3.setup(7105)
	check(gd3.load_game() and is_zero_approx(gd3.day_income) and gd3.day_income_day == today_local, "revenu du jour : remis à zéro si la sauvegarde date d'hier")
	saved.erase("day_income")
	saved.erase("day_income_day")
	fw = FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	fw.store_string(JSON.stringify(saved))
	fw.close()
	var gd4 := TycoonGame.new()
	gd4.setup(7106)
	check(gd4.load_game() and is_zero_approx(gd4.day_income) and gd4.day_income_day == today_local, "revenu du jour : ancienne sauvegarde sans champ → 0 €")
	gd.delete_save_files()
	gd.free()
	gd2.free()
	gd3.free()
	gd4.free()
	# 5) Contrats : expiration pendant l'absence, et pas de réparation gratuite garantie.
	var go := TycoonGame.new()
	go.setup(7107)
	go.start_fresh(false)
	check(go.start_contract("contract_start"), "hors ligne : contrat « Premiers pas » activé")
	var initial_deadline := float(go.contracts_active["contract_start"].remaining)
	check(go.apply_offline_progress(Time.get_unix_time_from_system() - 10.0) and is_equal_approx(float(go.contracts_active["contract_start"].remaining), initial_deadline - 10.0) and go.last_offline_summary.is_empty(), "hors ligne : pendant une courte absence, l'échéance avance sans gain")
	go.contracts_active["contract_start"]["remaining"] = 30.0
	check(go.apply_offline_progress(Time.get_unix_time_from_system() - 45.0) and not go.contracts_active.has("contract_start"), "hors ligne : un contrat expiré pendant l'absence est retiré")
	check(not go.apply_offline_progress(Time.get_unix_time_from_system() - 45.0), "hors ligne : 45 s avec 1 établi (moins d'une minute complète) ne donnent rien")
	go.contracts_active["contract_start"] = {"remaining": 500.0, "progress": 0}
	check(go.apply_offline_progress(Time.get_unix_time_from_system() - 90.0) and int(go.last_offline_summary.get("repairs", 0)) == 1 and go.contracts_active.has("contract_start") and is_equal_approx(float(go.contracts_active["contract_start"].remaining), 410.0), "hors ligne : 90 s donnent 1 réparation et font avancer l'échéance du contrat (reste %.0f s)" % float(go.contracts_active.get("contract_start", {}).get("remaining", -1.0)))
	go.contracts_active["contract_start"] = {"remaining": 30.0, "progress": 9}
	go.contracts_completed.erase("contract_start")
	check(go.apply_offline_progress(Time.get_unix_time_from_system() - 90.0) and int(go.last_offline_summary.get("repairs", 0)) == 1 and not go.contracts_active.has("contract_start") and not go.contracts_completed.has("contract_start"), "hors ligne : un contrat expiré n'est pas validé par les réparations hors ligne")
	go.delete_save_files()
	go.free()
	_clean_saves()

func _test_simplified_design() -> void:
	print("[3d] Refonte simplifiée : contenu, économie, ressources")
	var g := TycoonGame.new()
	g.setup(909)
	g.start_fresh(false)
	_clean_saves()
	check(g.c.shop_levels.size() == 5, "progression : 5 paliers de boutique")
	check(g.c.bench_tiers.size() == 3, "établis : 3 paliers d'amélioration")
	check(g.c.tech_roles.size() == 3 and g.c.cashier_roles.size() == 2, "employés : 3 grades techniciens et 2 grades accueil")
	check(g.c.cash_desk_levels.size() == 2, "caisse : 2 niveaux")
	check(g.c.trainings.size() == 4 and g.c.tools.size() == 6, "équipements : 4 formations et 6 outils")
	check(g.c.contracts.size() == 5, "missions : 5 contrats uniques")
	check(g.c.segments.size() == 3, "clients : 3 profils")
	check(g.c.base_categories == ["Smartphone"] and not g.is_category_unlocked("Tablette") and not g.is_category_unlocked("Console") and not g.is_category_unlocked("Laptop"), "catégories : Smartphone seule débloquée au départ")
	var bench_menu_ok := false
	for row in g.get_menu_rows("workbenches"):
		if str(row.get("key", "")) == "bench_upgrade_bench_1":
			var bsub := str(row.get("subtitle", ""))
			bench_menu_ok = bsub.contains("qualité +8 %") and not bsub.contains("qualité ×")
	check(bench_menu_ok, "menu établis : palier Pro affiché en qualité réelle (+8 %)")
	var desk_sub := ""
	for row in g.get_room_staff_rows("reception"):
		if str(row.get("key", "")) == "desk_upgrade":
			desk_sub = str(row.get("subtitle", ""))
	check(desk_sub.contains("réception ×1,25") and desk_sub.contains("appels ×1,15") and not desk_sub.contains("vitesse ×"), "menu accueil : sous-titre caisse sans doublon")
	check(g.c.has("tools") and not g.c.has("machines") and not g.c.has("research"), "machines et recherches fusionnées dans les outils")
	for segment in g.c.segments:
		var missing_keys: Array = []
		for seg_key in ["id", "name", "rep", "budget", "patience", "rep_mult", "preferred"]:
			if not segment.has(seg_key):
				missing_keys.append(seg_key)
		check(missing_keys.is_empty(), "profil client complet : %s" % segment.get("id", "?"))
	var tabs := ["shop", "workbenches", "tools", "contracts", "system"]
	var removed_terms := ["Passe de réparation", "Commande express", "Plan de rénovation", "Contrôle qualité", "Mission locale", "Boost ×2"]
	var unwanted_hits := 0
	for tab in tabs:
		var rows: Array = g.get_menu_rows(tab)
		check(rows.size() >= 2, "menu %s : %d lignes" % [tab, rows.size()])
		for row in rows:
			for field in ["title", "subtitle", "price", "reason", "status"]:
				for term in removed_terms:
					if str(row.get(field, "")).contains(term):
						unwanted_hits += 1
	check(unwanted_hits == 0, "interface : plus aucune ligne des systèmes supprimés")
	check(g.get_menu_rows("training").is_empty() and g.get_menu_rows("employees").is_empty(), "interface : onglet Formation fusionné dans Équipements, onglet Employés retiré (5 onglets, personnel dans la fiche pièce)")
	for removed_method in ["activate_boost", "upgrade_technician", "upgrade_room_item", "local_mission_current", "renovation_bonus", "staffing_need_rewards"]:
		if g.has_method(removed_method):
			check(false, "ancienne méthode encore présente : %s" % removed_method)
	check(not g.has_method("activate_boost") and not g.has_method("upgrade_room_item") and not g.has_method("local_mission_current"), "code : méthodes des systèmes supprimés retirées")
	# Économie centralisée : revenus, matériaux, réputation, XP, contrats.
	check(is_equal_approx(TycoonEconomy.MATERIAL_COST_PER_DIFFICULTY, 8.0) and is_equal_approx(TycoonEconomy.RATING_BASE, 2.8) and is_equal_approx(TycoonEconomy.RATING_PATIENCE_WEIGHT, 1.2) and is_equal_approx(TycoonEconomy.WARRANTY_REP_PENALTY, 4.0) and is_equal_approx(TycoonEconomy.LOST_CUSTOMER_REP_PENALTY, 12.0) and is_equal_approx(TycoonEconomy.BAD_REVIEW_REP_PENALTY, 2.0) and is_equal_approx(TycoonEconomy.EXCELLENT_REVIEW_REP_BONUS, 1.5), "économie : réglages d'équilibrage verrouillés (matériaux 8, note 2,8/1,2, pénalités 4/12/2)")
	var inc := TycoonEconomy.repair_income(100.0, 4.0)
	check(is_equal_approx(float(inc.material_cost), 32.0) and is_equal_approx(float(inc.net), 68.0), "économie : matériaux = 8 €/difficulté, revenu net = prix − matériaux")
	var inc_cap := TycoonEconomy.repair_income(30.0, 10.0)
	check(is_equal_approx(float(inc_cap.material_cost), 15.0), "économie : matériaux plafonnés à 50 % du prix")
	check(is_equal_approx(TycoonEconomy.quality_rep_multiplier(2.0), 1.25), "économie : qualité → réputation bornée")
	check(TycoonEconomy.level_from_xp(0) == 1 and TycoonEconomy.level_from_xp(100) == 2 and TycoonEconomy.level_from_xp(99999) == 8, "progression : 100 XP par niveau, 8 niveaux")
	check(is_equal_approx(TycoonEconomy.player_level_speed_bonus(1), 0.0) and is_equal_approx(TycoonEconomy.player_level_speed_bonus(8), 0.14), "progression : +2 % vitesse par niveau, +14 % au maximum")
	var reward := TycoonEconomy.contract_reward(g.contract_by_id("contract_start"), 0.05)
	check(is_equal_approx(float(reward.money), 630.0) and is_equal_approx(float(reward.rep), 60.0) and int(reward.xp) == 80, "missions : récompense contrat = argent + réputation + XP")
	g.room_items["office"] = {"office_desk": true}
	var contract_reward_ok := false
	for row in g.get_menu_rows("contracts"):
		if str(row.get("key", "")) == "contract_contract_start":
			var csub := str(row.get("subtitle", ""))
			contract_reward_ok = csub.contains("630 €") and csub.contains("+60 rép.") and csub.contains("+80 XP")
	g.room_items.erase("office")
	check(contract_reward_ok, "menu contrats : récompense avec bonus Bureau (+5 % → 630 €)")
	var seat_defs := GameContent.seat_points()
	var chair_defs := GameContent.seat_chairs()
	check(seat_defs.size() == TycoonGame.MAX_SEATS and chair_defs.size() == TycoonGame.MAX_SEATS and seat_defs[0].pos == chair_defs[0].pos and seat_defs[11].pos == chair_defs[11].pos, "sièges : 12 places alignées entre logique et décor")
	# Cible d'un client assis : toujours un Vector3 (position de siège), pas un dictionnaire.
	var seated_probe := _make_test_customer("cust_seat_target", "PhoneScreen")
	seated_probe.place = {"kind": "seat", "index": 0}
	var seat_target := g.customer_target_info(seated_probe)
	check(typeof(seat_target.get("point")) == TYPE_VECTOR3 and bool(seat_target.get("seated", false)), "clients : cible de siège = position Vector3 valide")
	seated_probe.place = {"kind": "seat", "index": 11}
	check(g.customer_target_info(seated_probe).point == chair_defs[11].pos, "clients : dernier siège (index 11) sur sa chaise dédiée")
	# Export complet : le preset Windows doit lister tous les scripts de jeu, données et scènes.
	var export_cfg := FileAccess.get_file_as_string("res://export_presets.cfg")
	var export_rx := RegEx.new()
	export_rx.compile("export_files=PackedStringArray\\(([^\\n]*)\\)")
	var export_match := export_rx.search(export_cfg)
	var export_files: Dictionary = {}
	if export_match != null:
		for token in export_match.get_string(1).split(","):
			var entry := token.strip_edges()
			if entry.begins_with("\"") and entry.ends_with("\"") and entry.length() >= 2:
				entry = entry.substr(1, entry.length() - 2)
			if entry.begins_with("res://"):
				export_files[entry] = true
	check(export_files.size() >= 149 and export_files.has("res://scripts/economy.gd") and export_files.has("res://scripts/character_kit.gd"), "export : preset Windows avec liste complète (%d fichiers)" % export_files.size())
	check(export_cfg.contains("export_filter=\"resources\"") and export_cfg.contains("exclude_filter=\"tests/*,tools/*\""), "export : filtre resources et exclusion des tests/tools actifs")
	var required_export: Array = ["res://icon.svg"]
	required_export.append_array(_res_files("res://scripts", ["gd"]))
	required_export.append_array(_res_files("res://data", []))
	required_export.append_array(_res_files("res://assets/audio", ["wav"]))
	required_export.append_array(_res_files("res://shaders", ["gdshader"]))
	required_export.append_array(_res_files("res://scenes", ["tscn"]))
	var missing_export: Array = []
	for path in required_export:
		if not export_files.has(path):
			missing_export.append(str(path))
	check(missing_export.is_empty() and required_export.size() >= 47, "export : scripts de jeu, données, effets sonores, shaders, scènes et icône inclus (%d fichiers runtime vérifiés)%s" % [required_export.size(), "" if missing_export.is_empty() else " — manquants : " + ", ".join(missing_export)])
	var missing_on_disk: Array = []
	for entry in export_files.keys():
		if not FileAccess.file_exists(entry):
			missing_on_disk.append(str(entry))
	check(missing_on_disk.is_empty(), "export : chaque fichier listé existe sur disque (%d fichiers vérifiés)" % export_files.size())
	var exported_apk_entries: Array = []
	var exported_apk_glbs := 0
	for entry in export_files.keys():
		var listed_path := str(entry)
		if listed_path.begins_with("res://assets/apk_game/"):
			exported_apk_entries.append(listed_path)
			if listed_path.ends_with(".glb"):
				exported_apk_glbs += 1
	var ch_on_disk := 0
	for disk_path in _res_files("res://assets/apk_game/prison_empire/models", ["glb"]):
		if str(disk_path).get_file().begins_with("ch_"):
			ch_on_disk += 1
	var apk_glbs_on_disk := _res_files("res://assets/apk_game", ["glb"]).size()
	var apk_pngs_on_disk := _res_files("res://assets/apk_game", ["png"]).size()
	check(exported_apk_entries.is_empty() and exported_apk_glbs == 0, "export : aucun asset apk_game (0 GLB, 0 sprite, 0 atlas) dans la liste blanche")
	check(ch_on_disk == 29 and apk_glbs_on_disk == 112 and apk_pngs_on_disk == 47 and not export_files.has("res://shaders/character_pose.gdshader"), "apk_game : sources conservées sur disque (112 GLB dont 29 ch_* et 47 PNG), non exportées (validation utilisateur requise avant suppression)")
	# Export : les aperçus de salle et les pictogrammes originaux de sol sont listés explicitement.
	var preview_rooms: Array = []
	for room_def in g.c.rooms:
		if str(room_def.id) != "reception":
			preview_rooms.append(str(room_def.id))
	var missing_previews: Array = []
	for rid in preview_rooms:
		var preview_path := "res://assets/ui/room_previews/%s.png" % str(rid)
		if not export_files.has(preview_path) or not FileAccess.file_exists(preview_path):
			missing_previews.append(preview_path)
	check(preview_rooms.size() == 10 and missing_previews.is_empty(), "export : les 10 aperçus de salle sont inclus dans la liste blanche et sur disque%s" % ("" if missing_previews.is_empty() else " — manquants : " + ", ".join(missing_previews)))
	var preview_hashes: Dictionary = {}
	var previews_distinct := true
	for rid in preview_rooms:
		var preview_path := "res://assets/ui/room_previews/%s.png" % str(rid)
		if not FileAccess.file_exists(preview_path):
			previews_distinct = false
			continue
		var preview_hash := FileAccess.get_md5(preview_path)
		if preview_hash == "" or preview_hashes.has(preview_hash):
			previews_distinct = false
		preview_hashes[preview_hash] = rid
		var preview_tex := load(preview_path) as Texture2D
		if preview_tex == null or preview_tex.get_width() != 720 or preview_tex.get_height() != 300:
			previews_distinct = false
	check(previews_distinct and preview_hashes.size() == preview_rooms.size(), "export : les 10 aperçus de salle 720×300 sont distincts deux à deux (identité visuelle par salle)")
	var room_icon_names: Array = []
	for raw_icon in GameContent.ROOM_ICON_KEYS.values():
		var icon_name := str(raw_icon)
		if not room_icon_names.has(icon_name):
			room_icon_names.append(icon_name)
	if not room_icon_names.has("room_default"):
		room_icon_names.append("room_default")
	var missing_room_icons: Array = []
	for icon_name in room_icon_names:
		var icon_path := "res://assets/ui/room_icons/%s.png" % str(icon_name)
		if not export_files.has(icon_path) or not FileAccess.file_exists(icon_path):
			missing_room_icons.append(icon_path)
	check(room_icon_names.size() == 11 and missing_room_icons.is_empty(), "export : les 11 pictogrammes de sol originaux (assets/ui/room_icons) sont inclus et sur disque%s" % ("" if missing_room_icons.is_empty() else " — manquants : " + ", ".join(missing_room_icons)))
	check(not export_files.has("res://scripts/apk_asset_library.gd") and not FileAccess.file_exists("res://scripts/apk_asset_library.gd"), "export : bibliothèque APK retirée du runtime et de la liste blanche (fichier absent)")
	var leaked_entries: Array = []
	for entry in export_files.keys():
		var listed_path := str(entry)
		if listed_path.begins_with("res://tests/") or listed_path.begins_with("res://tools/") or listed_path.begins_with("res://apk_local/"):
			leaked_entries.append(listed_path)
	check(leaked_entries.is_empty(), "export : aucun fichier tests/, tools/ ou apk_local/ dans la liste blanche")
	# Niveau joueur : déblocage de pièce testé.
	g.shop_level_index = 2
	g.money = 100000.0
	g.reputation = 1000.0
	g.xp = 0
	g.level = 1
	check(not g.unlock_room("storage") and not g.room_unlock_issues("storage").is_empty(), "progression : Réserve refusée sans niveau joueur 2")
	g.xp = 100
	g.level = g.level_from_xp(g.xp)
	check(g.unlock_room("storage"), "progression : Réserve débloquée au niveau joueur 2")
	# Cadeau quotidien : argent et réputation uniquement.
	var d := TycoonGame.new()
	d.setup(910)
	d.start_fresh(false)
	var day := 100
	var before_money := d.money
	var before_rep := d.reputation
	check(d.claim_daily_reward(day), "cadeau quotidien : réclamation du jour")
	var first_reward := d.daily_reward_for_day(1)
	check(absf((d.money - before_money) - float(first_reward.money)) < 0.01 and absf((d.reputation - before_rep) - float(first_reward.rep)) < 0.01, "cadeau quotidien : argent + réputation")
	check(not d.claim_daily_reward(day), "cadeau quotidien : une seule fois par jour")
	d.delete_save_files()
	d.free()
	g.delete_save_files()
	g.free()


func _test_quit_and_autosave_failures() -> void:
	print("[2c2] Fermeture et autosave : échec d'écriture signalé")
	var previous_path := TycoonGame.save_path
	var save_path := "user://savegame_test_quit.json"
	TycoonGame.save_path = save_path
	_clean_saves()
	var blocker_abs := ProjectSettings.globalize_path(save_path + ".tmp")
	if DirAccess.dir_exists_absolute(blocker_abs):
		DirAccess.remove_absolute(blocker_abs)

	# 1) Fermeture : échec réel d'écriture → pas de sortie, modale, annulation, nouvel essai.
	var g := TycoonGame.new()
	root.add_child(g)
	g.setup(940)
	g.start_fresh(false)
	g.money = 1234.0
	check(g.save_game(), "fermeture : sauvegarde initiale prête")
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.setup(g, null)
	await process_frame
	check(hud.toast_box.get_index() > hud.quit_save_popup.get_index() and hud.toast_box.z_index > 0, "fermeture : la modale d'échec reste sous les toasts")
	var m := QuitTestMain.new()
	m.game = g
	m.hud = hud
	root.add_child(m)
	await process_frame
	g.money = 2222.0
	DirAccess.make_dir_recursive_absolute(blocker_abs)
	m.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await process_frame
	check(m.quit_count == 0 and not m._quitting and m._quit_pending, "fermeture échouée : le jeu ne se ferme pas")
	check(hud.quit_save_popup.visible and hud.is_modal_open() and hud.blocks_world_input(), "fermeture échouée : modale bloquante affichée")
	check(hud.quit_save_body.text.contains("échoué") and hud.quit_save_body.text.contains("perdues"), "fermeture échouée : le joueur est averti de la perte possible")
	check(hud.quit_save_retry_button.visible and not hud.quit_save_retry_button.disabled and hud.quit_save_skip_button.visible and hud.quit_save_cancel_button.visible, "fermeture échouée : réessayer, quitter sans sauvegarder et annuler proposés")
	check(absf(float(g._read_save_file(save_path).get("money", 0.0)) - 1234.0) < 0.01, "fermeture échouée : la sauvegarde sur disque reste intacte")
	var body_before := hud.quit_save_body.text
	m.request_quit()
	await process_frame
	check(m.quit_count == 0 and m._quit_pending and hud.quit_save_popup.visible and hud.quit_save_body.text == body_before and hud.is_modal_open(), "fermeture : une deuxième demande pendant la modale ne ferme pas et ne change pas le message")

	hud.quit_save_cancel_button.pressed.emit()
	await process_frame
	check(not hud.quit_save_popup.visible and not m._quit_pending and m.quit_count == 0 and not hud.is_modal_open(), "fermeture échouée : annuler referme la modale et laisse jouer")
	m.request_quit()
	await process_frame
	check(hud.quit_save_popup.visible and m._quit_pending and m.quit_count == 0, "fermeture : une nouvelle demande réaffiche la modale")
	hud.quit_save_retry_button.pressed.emit()
	await process_frame
	check(m.quit_count == 0 and hud.quit_save_popup.visible and hud.quit_save_body.text.contains("encore"), "fermeture : réessayer en échec garde la modale et prévient encore")
	check(absf(float(g._read_save_file(save_path).get("money", 0.0)) - 1234.0) < 0.01, "fermeture : réessayer en échec ne modifie pas la sauvegarde")

	DirAccess.remove_absolute(blocker_abs)
	hud.quit_save_retry_button.pressed.emit()
	await process_frame
	check(m.quit_count == 1 and m._quitting and not hud.quit_save_popup.visible, "fermeture : réessayer réussi enregistre puis ferme")
	check(absf(float(g._read_save_file(save_path).get("money", 0.0)) - 2222.0) < 0.01, "fermeture : l'état courant (2 222 €) est écrit avant de quitter")
	m.request_quit()
	check(m.quit_count == 1, "fermeture : une demande après fermeture n'est pas rejouée")

	# 2) Quitter sans sauvegarder : choix explicite, aucune écriture.
	var m2 := QuitTestMain.new()
	m2.game = g
	m2.hud = hud
	root.add_child(m2)
	await process_frame
	g.money = 3333.0
	DirAccess.make_dir_recursive_absolute(blocker_abs)
	m2.request_quit()
	await process_frame
	check(hud.quit_save_popup.visible and m2.quit_count == 0, "quitter sans sauvegarder : la modale s'affiche d'abord")
	hud.quit_save_skip_button.pressed.emit()
	await process_frame
	check(m2.quit_count == 1 and not hud.quit_save_popup.visible, "quitter sans sauvegarder : la fermeture a lieu après le choix explicite")
	check(absf(float(g._read_save_file(save_path).get("money", 0.0)) - 2222.0) < 0.01, "quitter sans sauvegarder : le fichier n'est pas écrasé")
	DirAccess.remove_absolute(blocker_abs)

	# 3) Autosave : échec signalé une fois, reprise silencieuse après succès, pas de spam.
	hud.queue_free()
	m.queue_free()
	m2.queue_free()
	g.delete_save_files()
	g.queue_free()
	await process_frame
	_clean_saves()

	var ga := TycoonGame.new()
	root.add_child(ga)
	ga.setup(941)
	ga.start_fresh(false)
	ga.money = 1000.0
	check(ga.save_game(), "autosave : sauvegarde initiale prête")
	var huda := GameHUD.new()
	root.add_child(huda)
	huda.setup(ga, null)
	await process_frame
	var ma := QuitTestMain.new()
	ma.game = ga
	ma.hud = huda
	root.add_child(ma)
	await process_frame
	ga.money = 1500.0
	DirAccess.make_dir_recursive_absolute(blocker_abs)
	ma._autosave_step(29.9)
	await process_frame
	check(_toast_count_containing(huda, "sauvegarde automatique") == 0 and absf(float(ga._read_save_file(save_path).get("money", 0.0)) - 1000.0) < 0.01, "autosave : aucun essai ni alerte avant 30 s")
	ma._autosave_step(0.2)
	await process_frame
	check(_toast_count_containing(huda, "sauvegarde automatique") == 1, "autosave échouée : le joueur reçoit un avertissement")
	check(absf(float(ga._read_save_file(save_path).get("money", 0.0)) - 1000.0) < 0.01, "autosave échouée : la sauvegarde sur disque reste intacte")
	ma._autosave_step(30.1)
	await process_frame
	check(_toast_count_containing(huda, "sauvegarde automatique") == 1, "autosave : pas de répétition de l'alerte tant que l'échec continue")
	DirAccess.remove_absolute(blocker_abs)
	ma._autosave_step(30.1)
	await process_frame
	check(absf(float(ga._read_save_file(save_path).get("money", 0.0)) - 1500.0) < 0.01 and not ma._autosave_failed_warned, "autosave : l'écriture reprend quand le blocage disparaît")
	ga.money = 1800.0
	DirAccess.make_dir_recursive_absolute(blocker_abs)
	ma._autosave_step(30.1)
	await process_frame
	check(_toast_count_containing(huda, "sauvegarde automatique") == 2, "autosave : un nouvel échec après succès avertit à nouveau")
	DirAccess.remove_absolute(blocker_abs)

	# 4) Sauvegarde suspendue (verrou) : autosave silencieuse, fermeture avec message adapté.
	ga._save_locked_for_unreadable_save = true
	ga._save_recovery_kind = "blocked"
	huda._open_save_warning_popup()
	await process_frame
	check(huda.save_warning_popup.visible and huda.save_warning_new_game_button.focus_mode != Control.FOCUS_NONE, "sauvegarde verrouillée : modale de récupération ouverte et focusable")
	var toasts_before := huda.toast_box.get_child_count()
	ma._autosave_step(30.1)
	await process_frame
	check(huda.toast_box.get_child_count() == toasts_before and ga.is_save_suspended(), "autosave : sauvegarde verrouillée non tentée et aucun toast en boucle")
	var ms := QuitTestMain.new()
	ms.game = ga
	ms.hud = huda
	root.add_child(ms)
	await process_frame
	ms.request_quit()
	await process_frame
	check(huda.quit_save_popup.visible and huda.quit_save_body.text.contains("désactivée") and ms.quit_count == 0, "fermeture sauvegarde suspendue : message adapté et jeu maintenu ouvert")
	check(not huda.quit_save_retry_button.visible and huda.quit_save_hint.text.contains("Annulez"), "fermeture sauvegarde suspendue : réessayer masqué et conseil adapté")
	check(huda.save_warning_popup.visible and huda.save_warning_new_game_button.focus_mode == Control.FOCUS_NONE, "fermeture sur modale existante : actions du dessous retirées du focus")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	huda._unhandled_input(esc)
	await process_frame
	check(not huda.quit_save_popup.visible and huda.save_warning_popup.visible and not ms._quit_pending and ms.quit_count == 0, "fermeture : Échap annule et laisse la modale de récupération")
	check(huda.save_warning_new_game_button.focus_mode != Control.FOCUS_NONE, "fermeture : Échap restaure le focus de la modale du dessous")
	ms.request_quit()
	await process_frame
	check(huda.quit_save_popup.visible and ms.quit_count == 0, "fermeture sauvegarde suspendue : une nouvelle demande rouvre la modale")
	huda.quit_save_skip_button.pressed.emit()
	await process_frame
	check(ms.quit_count == 1 and not huda.quit_save_popup.visible, "fermeture sauvegarde suspendue : quitter sans sauvegarder après confirmation")

	if DirAccess.dir_exists_absolute(blocker_abs):
		DirAccess.remove_absolute(blocker_abs)
	ma.queue_free()
	ms.queue_free()
	huda.queue_free()
	ga.delete_save_files()
	ga.queue_free()
	await process_frame
	_clean_saves()
	TycoonGame.save_path = previous_path

func _test_world_and_hud() -> void:
	print("[4] Monde 3D + HUD simplifiés (headless)")
	_clean_saves()
	var g := TycoonGame.new()
	g.name = "TestGame"
	root.add_child(g)
	g.setup(777)
	g.start_fresh(false)
	var world := ShopWorld.new()
	world.name = "TestWorld"
	root.add_child(world)
	world.setup(g)
	var hud := GameHUD.new()
	hud.name = "TestHUD"
	var sofa := world.get_node_or_null("WaitingSofa") as Node3D
	var chairs := GameContent.seat_chairs()
	var sofa_ok := sofa != null and chairs.size() == world.seat_nodes.size()
	var shins_clear := sofa_ok
	if sofa_ok:
		for i in chairs.size():
			var seat: Node3D = world.seat_nodes[i]
			var furniture := seat
			if chairs[i].get("on_sofa", false):
				furniture = sofa
				sofa_ok = sofa_ok and seat.get_parent() == sofa and seat.global_position.distance_to(chairs[i].pos) < 0.001
			# Les genoux sont à 23 cm du bassin et le mollet a un rayon de 9 cm.
			var bounds := GlbFit.aabb_in_parent(furniture)
			var hip: Vector3 = chairs[i].pos
			var front := bounds.end.z - hip.z if chairs[i].facing == "north" else hip.z - bounds.position.z
			shins_clear = shins_clear and front > 0.05 and front < 0.14
	check(sofa_ok, "Accueil : les deux places du canapé sont alignées avec les clients assis")
	check(shins_clear, "Accueil — les douze assises soutiennent les clients et s’arrêtent avant leurs mollets")
	var plant: Vector2 = g.room_item_def("reception", "reception_decor").local
	check(plant.distance_to(g.slot_world_pos("bench_2")) > 1.4, "Accueil : la plante laisse le deuxième établi hybride dégagé")
	root.add_child(hud)
	hud.setup(g, world)
	await process_frame
	await process_frame
	check(int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)) == 720 and int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)) == 1280, "projet : résolution de référence 720×1280")
	# Toutes les pièces de la carte existent toujours avec leurs identifiants.
	# L'Accueil est la coque de base (map_shop) ; l'Atelier et les autres pièces sont dans room_nodes.
	var rooms_ok := true
	for room in g.c.rooms:
		if str(room.id) == "reception":
			continue
		if not world.room_nodes.has(str(room.id)):
			rooms_ok = false
			print("  pièce absente du monde : ", room.id)
	check(rooms_ok and world.room_nodes.size() == g.c.rooms.size() - 1 and not world.room_nodes.has("reception") and world.room_nodes.has("main_workshop"), "monde : Accueil de base (map_shop) + %d pièces aux mêmes identifiants, Atelier verrouillé présent" % (g.c.rooms.size() - 1))
	var base_shell := world.find_child("ShopShell", true, false)
	var base_bench := world.bench_visuals.get("bench_1") as Node3D
	var base_bench_pos: Vector2 = g.slot_world_pos("bench_1")
	check(world.main_props_root != null and base_shell != null and base_bench != null and g.slot_room_id("bench_1") == "reception" and Vector2(base_bench.position.x, base_bench.position.z).distance_to(base_bench_pos) < 0.05 and is_zero_approx(base_bench.position.y), "monde : Accueil de base et établi 1 hybride présents dans l'Accueil, sans nœud Room_reception")
	check(world.find_child("ReceptionEntranceMat", true, false) == null and world.find_child("ReceptionEntranceMatInset", true, false) == null and world.find_child("ReceptionGuideLine", true, false) == null and world.room_nodes.get("reception") == null, "Accueil : une seule entrée réelle (porte map_shop), sans tapis ni guide d'entrée en double")
	check(world.find_child("WallToolRackPrecision", true, false) != null and world.find_child("WallToolRackPower", true, false) != null and world.find_child("VendingMachine", true, false) != null and (world.bench_visuals.get("bench_1") as Node).find_child("BenchTools", true, false) != null, "monde : racks d'outils, distributeur et outils d'établi (Sculta/procéduraux) présents dans la boutique")
	# Alignement data/buildings/*.tres → fabrique visuelle réelle (Sculta/Kenney/procédural).
	var catalog_visuals_ok := true
	var catalog_markers := {"deco_plant": "PottedPlant", "display_shelf": "ShowcasePedestal", "outdoor_kiosk": "ShopCounter"}
	for bid in ["deco_plant", "waiting_bench", "display_shelf", "outdoor_kiosk", "cash_register"]:
		var bd: BuildingData = BuildingCatalog.by_id(bid)
		if bd == null:
			catalog_visuals_ok = false
			continue
		var visual: Node3D = world._create_placeable_visual(bd, 0, bd.footprint_cells(0))
		if visual == null or visual.find_children("*", "MeshInstance3D", true, false).is_empty():
			catalog_visuals_ok = false
		elif catalog_markers.has(bid):
			if visual.find_child(str(catalog_markers[bid]), true, false) == null:
				catalog_visuals_ok = false
		elif bid == "waiting_bench":
			var has_chair := false
			for node in visual.find_children("*", "Node3D", true, false):
				if str(node.get_meta("sculpta_source", "")) == "waiting_chair":
					has_chair = true
			if not has_chair:
				catalog_visuals_ok = false
		elif bid == "cash_register":
			var has_workstation := false
			for node in visual.find_children("*", "Node3D", true, false):
				if str(node.get_meta("kenney_source", "")) != "":
					has_workstation = true
			if not has_workstation:
				catalog_visuals_ok = false
		if visual != null:
			visual.free()
	check(catalog_visuals_ok, "data/buildings : les 5 .tres (plante, banc d'attente, présentoir, kiosque, caisse) pilotent un visuel réel aligné (Sculta/Kenney/procédural)")
	world.room_clicked.connect(hud.open_room)
	g.world_attached = true
	# Barre supérieure : niveau, vitesse, clients, argent.
	var hud_step_pct := int(round(TycoonGame.PLAYER_LEVEL_SPEED_STEP * 100.0))
	var hud_max_pct := int(round(TycoonGame.PLAYER_LEVEL_SPEED_MAX * 100.0))
	g.level = 2
	g.xp = TycoonGame.XP_PER_LEVEL
	hud._refresh_top_bar()
	check(hud.level_label.text == "2" and hud.level_label.tooltip_text.contains("Niveau 2") and hud.level_label.tooltip_text.contains("+%d %%" % hud_step_pct) and hud.level_label.tooltip_text.contains("XP"), "HUD : niveau 2 et bonus de vitesse +%d %% affichés" % hud_step_pct)
	check(hud.xp_ring != null and hud.xp_ring.level == 2 and is_zero_approx(hud.xp_ring.progress) and not hud.xp_ring.maxed and hud.xp_ring.tooltip_text.contains("Niveau 2") and hud.xp_ring.tooltip_text.contains("0 / 100 XP"), "HUD : rond d'expérience au niveau 2 (0 / 100 XP)")
	g.level = TycoonGame.PLAYER_LEVEL_MAX
	g.xp = TycoonGame.XP_FOR_MAX_LEVEL
	hud._refresh_top_bar()
	check(hud.level_label.text == str(TycoonGame.PLAYER_LEVEL_MAX) and hud.level_label.tooltip_text.contains("Niveau maximum") and hud.level_label.tooltip_text.contains("+%d %%" % hud_max_pct), "HUD : niveau maximum %d et bonus +%d %%" % [TycoonGame.PLAYER_LEVEL_MAX, hud_max_pct])
	check(hud.xp_ring.level == TycoonGame.PLAYER_LEVEL_MAX and hud.xp_ring.maxed and is_equal_approx(hud.xp_ring.progress, 1.0) and hud.xp_ring.tooltip_text.contains("Niveau maximum"), "HUD : rond d'expérience plein (or) au niveau maximum")
	g.level = 1
	g.xp = 0
	hud._refresh_top_bar()
	check(hud.xp_ring.level == 1 and is_zero_approx(hud.xp_ring.progress) and not hud.xp_ring.maxed, "HUD : rond d'expérience remis à niveau 1 / 0 XP")
	var rep_icon := hud.gauge_panel.find_child("Icon_star", true, false)
	var people_icon := hud.gauge_panel.find_child("Icon_people", true, false)
	var gauge_icons := hud.gauge_panel.find_children("Icon_*", "", true, false)
	var gauge_icons_ok := gauge_icons.size() == 2 and hud.gauge_panel.find_child("PlusRepButton", true, false) == null and hud.gauge_panel.find_child("PlusClientsButton", true, false) == null
	for gi in gauge_icons:
		if gi is TextureRect:
			gauge_icons_ok = false
	check(gauge_icons_ok and rep_icon != null and rep_icon is Control and not (rep_icon is TextureRect) and str(rep_icon.get("kind")) == "star" and people_icon != null and not (people_icon is TextureRect), "HUD : panneau étoile + clients avec icônes vectorielles procédurales (aucune texture, sans bouton « + »)")
	check(hud.rep_label.tooltip_text.contains("Réputation"), "HUD : infobulle réputation présente")
	# Rond d'expérience en haut à gauche : niveau dans le rond, clic = page compacte style HUD.
	g.level = 3
	g.xp = TycoonGame.XP_PER_LEVEL * 2 + 40
	hud._refresh_top_bar()
	check(hud.xp_ring.level == 3 and is_equal_approx(hud.xp_ring.progress, 0.4) and not hud.xp_ring.maxed and hud.xp_ring.mouse_filter == Control.MOUSE_FILTER_STOP and hud.xp_ring.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "HUD : rond d'expérience niveau 3 et progression 40 / 100 XP")
	check(hud.xp_ring.tooltip_text.contains("Niveau 3") and hud.xp_ring.tooltip_text.contains("40 / 100 XP"), "HUD : infobulle du rond d'expérience avec le niveau et l'XP")
	var ring_rect := hud.xp_ring.get_global_rect()
	var money_rect_v := hud.money_panel.get_global_rect()
	check(ring_rect.position.x <= money_rect_v.position.x and ring_rect.position.y < 100.0 and is_equal_approx(ring_rect.size.x, ring_rect.size.y), "HUD : badge de niveau carré en haut à gauche avant l'argent")
	var gear_rect := hud.settings_button.get_global_rect()
	var clock_rect_v := hud.clock_panel.get_global_rect()
	check(hud.top_bar.is_ancestor_of(hud.settings_button) and not hud.top_bar.is_ancestor_of(hud.info_button) and hud.settings_panel.is_ancestor_of(hud.info_button) and hud.clock_panel.get_node_or_null("SettingsButton") == null and hud.clock_panel.get_node_or_null("InfoButton") == null, "HUD : engrenage dans la barre, aide rangée dans le panneau GESTION DE LA PARTIE")
	var bar_rect_v := hud.top_bar.get_global_rect()
	check(gear_rect.position.x >= clock_rect_v.end.x - 0.5 and gear_rect.end.x <= bar_rect_v.end.x + 0.5 and gear_rect.position.y >= bar_rect_v.position.y - 0.5 and gear_rect.end.y <= bar_rect_v.end.y + 0.5 and gear_rect.size.x >= 48.0, "HUD : engrenage bleu tout à droite de la barre supérieure, dans ses limites (%s / %s)" % [str(gear_rect), str(clock_rect_v)])
	var ribbon_lbl := hud.level_panel.find_child("LevelRibbonLabel", true, false) as Label
	var expected_date := "Jour %d" % g.shop_day()
	check(hud.date_label != null and hud.date_label.text == expected_date and ribbon_lbl != null and ribbon_lbl.text == "Niveau" and hud.level_label.get_global_rect().end.x <= hud.level_panel.get_global_rect().end.x + 0.5 and hud.clock_label.get_global_rect().end.x <= clock_rect_v.end.x + 0.5, "HUD : ruban « Niveau », numéro dans le badge, jour simulé sous l’heure")
	# Barre de navigation basse : 2 boutons carrés bleu nuit à icône vectorielle couleur et libellé blanc.
	var nav_rect := hud.bottom_nav.get_global_rect()
	var vp_nav: Vector2 = hud._toast_layout_size()
	# Zone sûre mobile : encoche en haut et barre système en bas rétrécissent la racine du HUD.
	var safe_win_test := Vector2i(int(round(vp_nav.x * 1.5)), int(round(vp_nav.y * 1.5)))
	var safe_top_px := int(round(safe_win_test.y * 0.05))
	var safe_bottom_px := int(round(safe_win_test.y * 0.03))
	var safe_rect_test := Rect2i(Vector2i(0, safe_top_px), Vector2i(safe_win_test.x, safe_win_test.y - safe_top_px - safe_bottom_px))
	var safe_insets_test := GameHUD.safe_area_insets(safe_win_test, Vector2i.ZERO, safe_rect_test, vp_nav)
	check(absf(safe_insets_test.y - vp_nav.y * 0.05) < 0.5 and absf(safe_insets_test.w - vp_nav.y * 0.03) < 0.5 and is_zero_approx(safe_insets_test.x) and is_zero_approx(safe_insets_test.z) and GameHUD.corner_guard_insets(safe_insets_test, GameHUD.MOBILE_CORNER_INSET).is_equal_approx(Vector4(GameHUD.MOBILE_CORNER_INSET, safe_insets_test.y, GameHUD.MOBILE_CORNER_INSET, safe_insets_test.w)) and GameHUD.safe_area_insets(Vector2i(1080, 2400), Vector2i.ZERO, Rect2i(0, 90, 1080, 2240), Vector2(720, 1600)).is_equal_approx(Vector4(0.0, 60.0, 0.0, 1600.0 / 2400.0 * 70.0)), "HUD : zone sûre convertie en unités du HUD (encoche en haut, barre système en bas, garde des coins arrondis) %s" % str(safe_insets_test))
	hud.safe_area_window = safe_win_test
	hud.safe_area_override = safe_rect_test
	hud._apply_safe_area()
	await process_frame
	var safe_bar_top := hud.top_bar.get_global_rect()
	var safe_bar_nav := hud.bottom_nav.get_global_rect()
	check(safe_bar_top.position.y >= safe_insets_test.y + 7.5 and safe_bar_top.position.y <= safe_insets_test.y + 9.0 and safe_bar_top.position.x >= safe_insets_test.x + 7.5 and safe_bar_nav.end.y <= vp_nav.y - safe_insets_test.w - 9.0 and safe_bar_nav.end.y >= vp_nav.y - safe_insets_test.w - 11.0 and safe_bar_nav.end.x <= vp_nav.x - safe_insets_test.z - 11.5, "HUD : zone sûre mobile : barre supérieure sous l'encoche et les coins arrondis, barre basse au-dessus de la barre système et des coins arrondis (%s / %s)" % [str(safe_bar_top), str(safe_bar_nav)])
	# Découpe latérale asymétrique et larges zones système. Même les fenêtres
	# flottantes doivent rester entièrement dans la partie utilisable du téléphone.
	hud.safe_area_window = Vector2i(720, 1280)
	hud.safe_area_override = Rect2i(74, 135, 591, 1045)
	hud._apply_safe_area()
	hud._open_daily_popup()
	await process_frame
	await process_frame
	var usable := hud.root.get_global_rect().grow(1)
	for widget in [hud.top_bar, hud.bottom_nav, hud.daily_popup.get_node("Center/Card")]:
		check(usable.encloses(widget.get_global_rect()), "HUD : %s reste dans la zone sûre asymétrique (%s)" % [widget.name, str(widget.get_global_rect())])
	hud._close_daily_popup()
	hud.safe_area_override = Rect2i()
	hud.safe_area_window = Vector2i.ZERO
	hud._apply_safe_area()
	await process_frame
	check(is_zero_approx(hud.safe_insets.x) and is_zero_approx(hud.safe_insets.y) and hud.top_bar.get_global_rect().position.y <= 9.0 and hud.top_bar.get_global_rect().position.x <= 9.0 and hud.bottom_nav.get_global_rect().end.y >= vp_nav.y - 11.0 and hud.bottom_nav.get_global_rect().end.x >= vp_nav.x - 13.0, "HUD : sans zone sûre (ordinateur), la barre supérieure reste à 8 px et la barre basse à 10 px du bord")
	var nav_expected := ["Atelier", "Contrats"]
	var nav_labels: Array = []
	var nav_sizes_ok := true
	for raw_nav in GameHUD.NAV_ITEMS:
		var nav_key := str(raw_nav[0])
		var nav_btn: Button = hud.nav_buttons.get(nav_key) as Button
		if nav_btn == null or not nav_btn.visible or nav_btn.get_global_rect().size.y < 84.0 or nav_btn.get_global_rect().size.x < 90.0:
			nav_sizes_ok = false
			continue
		var nav_lbl := nav_btn.find_child("NavLabel", true, false) as Label
		var nav_icon := nav_btn.find_child("NavIcon", true, false) as Control
		nav_labels.append(nav_lbl.text if nav_lbl != null else "")
		if nav_lbl == null or nav_lbl.text != str(raw_nav[1]) or nav_icon == null or nav_icon is TextureRect or str(nav_icon.get("kind")) != str(raw_nav[2]):
			nav_sizes_ok = false
	check(hud.bottom_nav != null and hud.bottom_nav.visible and hud.nav_buttons.size() == 2 and hud.bottom_nav.get_child_count() == 2 and nav_sizes_ok and nav_labels == nav_expected, "HUD : barre basse à 2 boutons bleu nuit (icône vectorielle couleur + libellé blanc) : %s" % str(nav_labels))
	check(hud.bottom_nav.get_index() < hud.menu_panel.get_index() and hud.bottom_nav.get_index() < hud.room_panel.get_index() and hud.bottom_nav.get_index() < hud.toast_box.get_index() and hud.bottom_nav.get_index() > hud.top_bar.get_index(), "HUD : barre basse sous les panneaux et les notifications, au-dessus du monde")
	check(nav_rect.position.x >= 0.0 and nav_rect.end.x <= vp_nav.x + 0.5 and nav_rect.position.y >= vp_nav.y - 120.0 and nav_rect.end.y <= vp_nav.y + 0.5 and nav_rect.end.y >= vp_nav.y - 14.0 and nav_rect.size.x >= vp_nav.x - 30.0 and is_equal_approx(nav_rect.size.y, GameHUD.NAV_BAR_HEIGHT), "HUD : barre basse collée en bas de l'écran, pleine largeur (%s)" % str(nav_rect))
	var nav_btn_contracts := hud.nav_buttons["contracts"] as Button
	var nav_saved_contracts: Dictionary = g.contracts_active.duplicate(true)
	check(hud.contracts_badge != null and not hud.contracts_badge.visible, "HUD : pastille des contrats masquée sans contrat en cours")
	g.contracts_active.clear()
	g.contracts_active["contract_start"] = {"remaining": 300.0, "progress": 0}
	g.contracts_active["contract_tablets"] = {"remaining": 300.0, "progress": 0}
	g.contracts_active["contract_gamers"] = {"remaining": 300.0, "progress": 0}
	hud._refresh_bottom_nav()
	check(hud.contracts_badge.visible and hud.contracts_badge_label.text == "3" and hud.contracts_badge.get_global_rect().end.y > nav_rect.position.y, "HUD : pastille rouge « 3 » sur le bouton Contrats quand 3 contrats sont en cours")
	g.contracts_active.erase("contract_tablets")
	g.contracts_active.erase("contract_gamers")
	hud._refresh_bottom_nav()
	check(hud.contracts_badge.visible and hud.contracts_badge_label.text == "1", "HUD : pastille des contrats mise à jour quand il ne reste qu'un contrat en cours")
	g.contracts_active.erase("contract_start")
	hud._refresh_bottom_nav()
	check(not hud.contracts_badge.visible, "HUD : pastille masquée quand le dernier contrat en cours est terminé")
	g.contracts_active["contract_start"] = {"remaining": 300.0, "progress": 0}
	g.contracts_active["contract_tablets"] = {"remaining": 300.0, "progress": 0}
	g.contracts_active["contract_gamers"] = {"remaining": 300.0, "progress": 0}
	hud._refresh_bottom_nav()
	nav_btn_contracts.pressed.emit()
	await process_frame
	var menu_rect_nav := hud.menu_panel.get_global_rect()
	check(hud.menu_open and hud.menu_panel.visible and hud.active_tab == "contracts" and menu_rect_nav.end.y <= nav_rect.position.y + 0.5 and hud._nav_state_key == "contracts", "HUD : bouton Contrats ouvre l'onglet CONTRATS au-dessus de la barre basse, bouton en surbrillance (%s)" % str(menu_rect_nav))
	check(hud.contracts_badge.visible and hud.contracts_badge_label.text == "3", "HUD : pastille des contrats visible devant le menu ouvert")
	nav_btn_contracts.pressed.emit()
	await process_frame
	check(not hud.menu_open and not hud.menu_panel.visible and hud._nav_state_key == "", "HUD : second appui sur Contrats referme le menu")
	g.contracts_active.clear()
	g.contracts_active.merge(nav_saved_contracts, true)
	hud._refresh_bottom_nav()
	hud.nav_buttons["shop"].pressed.emit()
	await process_frame
	check(hud.menu_open and hud.active_tab in GameHUD.WORKSHOP_TABS, "HUD : Atelier ouvre un achat accessible")
	for tab_key in GameHUD.WORKSHOP_TABS:
		hud.tab_buttons[tab_key].pressed.emit()
		await process_frame
		check(hud.menu_open and hud.active_tab == tab_key and hud._nav_state_key == "shop", "HUD : achats regroupés, onglet " + tab_key)
	hud.nav_buttons["shop"].pressed.emit()
	check(not hud.menu_open, "HUD : Atelier referme la feuille quel que soit l'onglet")
	hud.open_room("reception")
	for _nf in 4:
		await process_frame
	var room_rect_nav := hud.room_panel.get_global_rect()
	check(hud.room_tabs.has("tech_hire") and hud.room_tabs.has("reception_counter") and not hud.nav_buttons.has("staff") and room_rect_nav.end.y <= nav_rect.position.y + 0.5 and room_rect_nav.position.y > 0, "HUD : employés et modules dans la même grille au-dessus de la barre")
	check(hud.close_current_panel() and not hud.room_panel.visible and hud.current_room_id == "", "HUD : Retour ferme la fiche")
	hud._on_money_panel_pressed()
	await process_frame
	var stats_rect_nav := hud.stats_panel.get_global_rect()
	check(hud.stats_open and hud.stats_panel.visible and stats_rect_nav.position.y >= 94.0 and stats_rect_nav.end.y <= nav_rect.position.y + 0.5 and stats_rect_nav.end.x <= vp_nav.x + 0.5 and hud._nav_state_key == "" and hud.stats_grid.get_child_count() == 12 and hud.blocks_world_input() and world.input_locked, "HUD : solde ouvre le panneau STATISTIQUES à 12 tuiles au-dessus de la barre basse (%s)" % str(stats_rect_nav))
	var stats_clients_n: int = g.clients_served
	var stats_repairs_n: int = g.repairs_completed
	var stats_rooms_n: int = (g.c.get("rooms", []) as Array).size()
	check((hud.stats_value_labels["money"] as Label).text == g.fmt_money(g.money) and (hud.stats_value_labels["level"] as Label).text == "%d / %d" % [g.level, TycoonGame.PLAYER_LEVEL_MAX] and (hud.stats_value_labels["xp"] as Label).text == "%d / %d" % [mini(g.xp, TycoonGame.XP_FOR_MAX_LEVEL), TycoonGame.XP_FOR_MAX_LEVEL] and (hud.stats_value_labels["clients"] as Label).text == str(stats_clients_n) and (hud.stats_value_labels["repairs"] as Label).text == str(stats_repairs_n) and (hud.stats_value_labels["rooms"] as Label).text == "%d / %d" % [g.unlocked_rooms.size(), stats_rooms_n] and (hud.stats_value_labels["contracts_done"] as Label).text == "%d / %d" % [g.contracts_completed.size(), g.c.contracts.size()], "HUD : statistiques reflètent l'état réel (argent, niveau, XP, clients, réparations, pièces, contrats)")
	var esc_stats := InputEventKey.new()
	esc_stats.keycode = KEY_ESCAPE
	esc_stats.pressed = true
	hud._unhandled_input(esc_stats)
	check(not hud.stats_open and not hud.stats_panel.visible and hud._nav_state_key == "" and not hud.blocks_world_input() and not world.input_locked, "HUD : Échap referme les statistiques et débloque le monde")
	hud._on_money_panel_pressed()
	await process_frame
	var click_stats := InputEventMouseButton.new()
	click_stats.button_index = MOUSE_BUTTON_LEFT
	click_stats.pressed = true
	hud._unhandled_input(click_stats)
	check(not hud.stats_open and not hud.stats_panel.visible and not hud.blocks_world_input() and not world.input_locked, "HUD : clic hors du panneau referme les statistiques et débloque le monde")
	hud._on_money_panel_pressed()
	await process_frame
	hud._on_money_panel_pressed()
	await process_frame
	check(not hud.stats_open and not hud.stats_panel.visible and hud._nav_state_key == "", "HUD : second appui sur le solde referme le panneau")
	hud._open_daily_popup()
	await process_frame
	hud._on_money_panel_pressed()
	(hud.nav_buttons["contracts"] as Button).pressed.emit()
	await process_frame
	check(hud.daily_popup.visible and not hud.stats_open and not hud.stats_panel.visible and not hud.menu_open and not hud.menu_panel.visible and hud._nav_state_key == "", "HUD : la barre basse est ignorée pendant une modale (cadeau du jour)")
	hud._close_daily_popup()
	await process_frame
	check(hud.level_page != null and not hud.level_page.visible and not hud.level_page_open, "HUD : page de niveau présente, fermée au repos")
	var ring_press := InputEventMouseButton.new()
	ring_press.button_index = MOUSE_BUTTON_LEFT
	ring_press.pressed = true
	var ring_release := InputEventMouseButton.new()
	ring_release.button_index = MOUSE_BUTTON_LEFT
	ring_release.pressed = false
	hud.xp_ring._gui_input(ring_press)
	check(not hud.level_page_open, "HUD : rond d'expérience : appui seul n'ouvre pas la page")
	hud.xp_ring._gui_input(ring_release)
	await process_frame
	var level_texts: Array = []
	for lbl in hud.level_page.find_children("*", "Label", true, false):
		level_texts.append((lbl as Label).text)
	var level_flat := " | ".join(level_texts)
	check(hud.level_page_open and hud.level_page.visible and hud.blocks_world_input() and world.input_locked and hud.level_page.mouse_filter == Control.MOUSE_FILTER_STOP, "HUD : clic sur le rond d'expérience ouvre la page de niveau et verrouille le monde")
	check(level_flat.contains("NIVEAU") and level_flat.contains("Niveau 3 sur 8") and level_flat.contains("40 / 100 XP dans ce niveau") and level_flat.contains("60 XP avant le niveau 4") and level_flat.contains("XP totale : 240 / 700") and level_flat.contains("+4 %"), "HUD : page de niveau affiche niveau 3, XP dans le niveau, XP totale et bonus +4 %")
	check(hud.xp_page_ring != null and hud.xp_page_ring.level == 3 and is_equal_approx(hud.xp_page_ring.progress, 0.4) and hud.xp_page_ring.mouse_filter == Control.MOUSE_FILTER_IGNORE and is_equal_approx(hud.level_page_bar.value, 0.4) and is_equal_approx(hud.level_page_bar.max_value, 1.0), "HUD : page de niveau : anneau et barre à 40 % (non cliquables)")
	check(hud.xp_page_ring.rich and hud.xp_page_ring.custom_minimum_size.x >= 200.0 and hud.xp_page_ring.size.x >= 200.0 and not hud.xp_ring.rich and hud.xp_page_ring._xp_arc_color(0.0, false) != hud.xp_page_ring._xp_arc_color(1.0, false) and hud.xp_page_ring._xp_arc_color(0.5, true) != hud.xp_page_ring._xp_arc_color(0.5, false), "HUD : page de niveau : grand badge détaillé (LVL, anneau dégradé, or au max) et petit rond de la barre inchangé")
	var level_close_b := hud.level_page.find_child("LevelPageCloseButton", true, false) as Button
	check(level_close_b != null and level_close_b.focus_mode == Control.FOCUS_ALL and level_close_b.has_focus(), "HUD : page de niveau avec croix de fermeture et focus clavier sur la croix")
	if level_close_b != null:
		level_close_b.pressed.emit()
		await process_frame
	check(not hud.level_page_open and not hud.level_page.visible and not hud.blocks_world_input() and not world.input_locked and hud.xp_ring.has_focus(), "HUD : la croix referme la page de niveau et rend le focus au rond")
	# Mise à jour en direct : un gain d'XP réel pendant que la page est ouverte.
	hud.xp_ring.pressed.emit()
	await process_frame
	g._add_xp_no_notify(10, false)
	g._notify()
	await process_frame
	await process_frame
	check(g.level == 3 and g.xp == 250 and is_equal_approx(hud.xp_ring.progress, 0.5) and is_equal_approx(hud.xp_page_ring.progress, 0.5) and is_equal_approx(hud.level_page_bar.value, 0.5) and hud.level_page_xp_label.text == "50 / 100 XP dans ce niveau" and hud.level_page_next_label.text == "50 XP avant le niveau 4" and hud.level_page_total_label.text == "XP totale : 250 / 700", "HUD : page de niveau et rond mis à jour en direct quand l'XP change")
	hud._close_level_page()
	g.xp = 240
	hud._refresh_top_bar()
	await process_frame
	# Clavier / manette : action ui_accept sur le rond focalisé.
	var ring_enter := InputEventKey.new()
	ring_enter.keycode = KEY_ENTER
	ring_enter.physical_keycode = KEY_ENTER
	ring_enter.pressed = true
	hud.xp_ring._gui_input(ring_enter)
	await process_frame
	check(hud.level_page_open and hud.level_page.visible, "HUD : touche Entrée sur le rond ouvre la page de niveau")
	hud._close_level_page()
	var ring_space := InputEventKey.new()
	ring_space.keycode = KEY_SPACE
	ring_space.pressed = true
	hud.xp_ring._gui_input(ring_space)
	await process_frame
	check(hud.level_page_open and hud.level_page.visible, "HUD : touche Espace sur le rond ouvre la page de niveau")
	hud._close_level_page()
	var ring_pad := InputEventJoypadButton.new()
	ring_pad.button_index = JOY_BUTTON_A
	ring_pad.pressed = true
	hud.xp_ring._gui_input(ring_pad)
	await process_frame
	check(hud.level_page_open and hud.level_page.visible, "HUD : bouton manette A sur le rond ouvre la page de niveau")
	hud._close_level_page()
	# Le panneau diamant de niveau (en haut à droite) ouvre la même page.
	var page_right_click := InputEventMouseButton.new()
	page_right_click.button_index = MOUSE_BUTTON_RIGHT
	page_right_click.pressed = true
	var page_left_click := InputEventMouseButton.new()
	page_left_click.button_index = MOUSE_BUTTON_LEFT
	page_left_click.pressed = true
	check(hud.level_panel.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "HUD : panneau diamant de niveau cliquable")
	hud._on_level_chip_input(page_left_click)
	await process_frame
	check(hud.level_page_open and hud.level_page.visible, "HUD : clic sur le panneau diamant de niveau ouvre la même page")
	hud._close_level_page()
	# Fermeture croix / clic hors panneau / Échap et exclusions mutuelles.
	hud.xp_ring.pressed.emit()
	await process_frame
	hud._unhandled_input(page_right_click)
	check(hud.level_page_open and hud.level_page.visible, "HUD : clic droit hors de la page de niveau la laisse ouverte")
	hud._unhandled_input(page_left_click)
	check(not hud.level_page_open and not hud.level_page.visible and not hud.blocks_world_input(), "HUD : clic gauche hors de la page de niveau la ferme")
	hud.xp_ring.pressed.emit()
	await process_frame
	check(hud.level_page_open and hud.level_page.visible, "HUD : le rond d'expérience rouvre la page de niveau")
	var esc_level := InputEventKey.new()
	esc_level.keycode = KEY_ESCAPE
	esc_level.pressed = true
	hud._unhandled_input(esc_level)
	check(not hud.level_page_open and not hud.level_page.visible and not hud.blocks_world_input(), "HUD : Échap referme la page de niveau")
	hud._set_menu_open(true)
	await process_frame
	hud.xp_ring.pressed.emit()
	await process_frame
	check(hud.level_page_open and not hud.menu_open and not hud.menu_panel.visible, "HUD : ouvrir la page de niveau depuis le menu referme le menu")
	hud._toggle_settings_panel()
	await process_frame
	check(hud.settings_open and not hud.level_page_open and not hud.level_page.visible, "HUD : ouvrir les Paramètres referme la page de niveau")
	hud._close_settings_panel()
	await process_frame
	hud._toggle_level_page()
	await process_frame
	hud._open_daily_popup()
	await process_frame
	check(hud.daily_popup.visible and not hud.level_page_open and not hud.level_page.visible, "HUD : ouvrir le cadeau du jour referme la page de niveau")
	hud._close_daily_popup()
	await process_frame
	hud._toggle_level_page()
	await process_frame
	hud._open_help_popup()
	await process_frame
	check(hud.help_popup.visible and not hud.level_page_open and not hud.level_page.visible and not world.input_locked, "HUD : ouvrir l'aide referme la page de niveau et débloque le monde")
	hud._close_help_popup()
	await process_frame
	hud.open_room("reception")
	await process_frame
	hud.xp_ring.pressed.emit()
	await process_frame
	check(hud.level_page_open and not hud.room_panel.visible and world.input_locked, "HUD : ouvrir la page de niveau referme la fiche pièce et verrouille le monde")
	hud._close_level_page()
	await process_frame
	hud._set_menu_open(true)
	await process_frame
	check(not hud.level_page_open and hud.menu_open, "HUD : ouvrir le menu referme la page de niveau")
	hud._set_menu_open(false)
	await process_frame
	g.level = TycoonGame.PLAYER_LEVEL_MAX
	g.xp = TycoonGame.XP_FOR_MAX_LEVEL
	hud._refresh_top_bar()
	hud._open_level_page()
	await process_frame
	check(hud.level_page_level_label.text == "Niveau maximum 8 sur 8" and hud.level_page_xp_label.text == "100 / 100 XP dans ce niveau" and hud.level_page_next_label.text == "Niveau maximum atteint" and hud.level_page_total_label.text == "XP totale : 700 / 700" and hud.level_page_bonus_label.text.contains("+%d %%" % hud_max_pct) and hud.xp_page_ring.maxed and is_equal_approx(hud.level_page_bar.value, 1.0), "HUD : page de niveau maximum (XP complète, bonus +%d %%)" % hud_max_pct)
	hud._close_level_page()
	g.level = 1
	g.xp = 0
	hud._refresh_top_bar()
	hud._refresh_clients()
	check(hud.clients_label.tooltip_text.contains("Satisfaction des clients") and not hud.clients_label.tooltip_text.contains("besoin"), "HUD : infobulle clients sans besoins d'accueil")
	check(not hud.find_child("BoostButton", true, false), "HUD : bouton Boost ×2 supprimé")
	check(hud.help_popup != null and not hud.help_popup.visible, "HUD : panneau d'aide présent, fermé au repos")
	hud._toggle_help_popup()
	await process_frame
	var help_labels: Array = []
	var stack: Array = [hud.help_popup]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label:
			help_labels.append((n as Label).text)
		for ch in n.get_children():
			stack.append(ch)
	var help_txt := " ".join(help_labels)
	check(hud.help_popup.visible and hud.speed_buttons.size() == 3 and hud.settings_panel.is_ancestor_of(hud.speed_buttons[1]) and hud.settings_panel.is_ancestor_of(hud.daily_button), "HUD : vitesses et cadeau directement dans les réglages ×1, ×2, ×4")
	check(not help_txt.to_lower().contains("boost") and not help_txt.contains("FORMATION"), "HUD : aide sans boost ni onglet Formation (%s)" % help_txt.left(120))
	var help_close_b := hud.help_popup.find_child("HelpCloseButton", true, false) as Button
	check(help_close_b != null and hud.help_popup.mouse_filter == Control.MOUSE_FILTER_STOP, "HUD : aide avec croix de fermeture, panneau qui intercepte les clics intérieurs")
	if help_close_b != null:
		help_close_b.pressed.emit()
		await process_frame
	check(not hud.help_popup.visible, "HUD : la croix referme l'aide")
	hud._toggle_help_popup()
	await process_frame
	var outside_click := InputEventMouseButton.new()
	outside_click.button_index = MOUSE_BUTTON_LEFT
	outside_click.pressed = true
	var outside_right_click := InputEventMouseButton.new()
	outside_right_click.button_index = MOUSE_BUTTON_RIGHT
	outside_right_click.pressed = true
	check(hud.help_popup.visible, "HUD : le bouton AIDE rouvre l'aide")
	hud._unhandled_input(outside_right_click)
	check(hud.help_popup.visible, "HUD : le clic droit hors de l'aide la laisse ouverte (caméra)")
	hud._unhandled_input(outside_click)
	check(not hud.help_popup.visible, "HUD : clic gauche hors de l'aide ferme l'aide")
	hud._toggle_help_popup()
	await process_frame
	hud._toggle_help_popup()
	check(not hud.help_popup.visible, "HUD : le bouton AIDE referme le panneau d'aide")
	# Paramètres : panneau minimaliste, croix, clic hors panneau, Échap et confirmation.
	check(hud.settings_button != null and hud.settings_panel != null and not hud.settings_panel.visible and not hud.settings_open, "HUD : bouton et panneau Paramètres présents, fermés au repos")
	hud.settings_button.pressed.emit()
	await process_frame
	var settings_texts: Array = []
	for lbl in hud.settings_panel.find_children("*", "Label", true, false):
		settings_texts.append((lbl as Label).text)
	var settings_flat := " | ".join(settings_texts)
	check(hud.settings_open and hud.settings_panel.visible and hud.blocks_world_input(), "HUD : le bouton engrenage ouvre les Paramètres et verrouille le monde")
	check(settings_flat.contains("GESTION DE LA PARTIE") and hud.settings_save_button.text == "ENREGISTRER" and hud.settings_reset_button.text == "RÉINITIALISER", "HUD : sauvegarde et réinitialisation disponibles directement")
	check(hud.settings_panel.mouse_filter == Control.MOUSE_FILTER_STOP and hud.settings_reset_button.text == "RÉINITIALISER" and not hud.settings_confirm_panel.visible, "HUD : Paramètres et réinitialisation non armée au repos")
	check(hud.settings_save_button.size.y >= 64 and hud.settings_reset_button.size.y >= 64, "HUD : commandes tactiles des réglages")
	var settings_close_b := hud.settings_panel.find_child("SettingsCloseButton", true, false) as Button
	check(settings_close_b != null, "HUD : Paramètres avec croix de fermeture")
	if settings_close_b != null:
		settings_close_b.pressed.emit()
		await process_frame
	check(not hud.settings_open and not hud.settings_panel.visible and not hud.blocks_world_input(), "HUD : la croix referme les Paramètres")
	hud._toggle_settings_panel()
	await process_frame
	hud._unhandled_input(outside_click)
	check(not hud.settings_open and not hud.settings_panel.visible and not hud.blocks_world_input(), "HUD : clic gauche hors des Paramètres ferme le panneau")
	hud._toggle_settings_panel()
	await process_frame
	hud._unhandled_input(outside_right_click)
	check(hud.settings_open and hud.settings_panel.visible, "HUD : clic droit hors des Paramètres laisse le panneau ouvert")
	hud.settings_reset_button.pressed.emit()
	check(hud.settings_armed and hud.settings_confirm_panel.visible and hud.settings_reset_button.text == "RÉINITIALISER" and hud.settings_confirm_ok != null and hud.settings_confirm_ok.text == "EFFACER ET RECOMMENCER" and hud.settings_reset_cancel_button != null and hud.settings_reset_cancel_button.text == "ANNULER" and hud.settings_reset_cancel_button.has_focus(), "HUD : réinitialisation armée avec confirmation visible (ANNULER / EFFACER ET RECOMMENCER, focus sur ANNULER)")
	check(settings_flat.contains("Réinitialiser la partie ?") and settings_flat.contains("Votre progression sera effacée.") and settings_flat.contains("Cette action est irréversible."), "HUD : confirmation de réinitialisation avec titre, avertissement et mention irréversible")
	hud.settings_reset_button.pressed.emit()
	check(hud.settings_armed and hud.settings_confirm_panel.visible, "HUD : second clic sur RÉINITIALISER ne remet pas la partie à zéro directement")
	var reset_cancel_b := hud.settings_panel.find_child("SettingsResetCancelButton", true, false) as Button
	if reset_cancel_b != null:
		reset_cancel_b.pressed.emit()
	check(not hud.settings_armed and not hud.settings_confirm_panel.visible and hud.settings_reset_button.text == "RÉINITIALISER" and hud.settings_reset_button.has_focus(), "HUD : annulation désarme la réinitialisation et rend le focus à RÉINITIALISER")
	hud.settings_reset_button.pressed.emit()
	var esc_ev := InputEventKey.new()
	esc_ev.keycode = KEY_ESCAPE
	esc_ev.pressed = true
	hud._unhandled_input(esc_ev)
	check(hud.settings_open and not hud.settings_armed and not hud.settings_confirm_panel.visible and hud.settings_reset_button.has_focus(), "HUD : Échap désarme d'abord la réinitialisation et rend le focus à RÉINITIALISER")
	hud._unhandled_input(esc_ev)
	check(not hud.settings_open and not hud.settings_panel.visible and not hud.blocks_world_input(), "HUD : Échap referme les Paramètres")
	hud._set_menu_open(true)
	await process_frame
	hud.settings_button.pressed.emit()
	await process_frame
	check(hud.settings_open and not hud.menu_open and not hud.menu_panel.visible, "HUD : ouvrir les Paramètres depuis le menu referme le menu")
	hud._open_help_popup()
	await process_frame
	check(hud.help_popup.visible and not hud.settings_open and not hud.settings_panel.visible, "HUD : ouvrir l'aide referme les Paramètres")
	hud._close_help_popup()
	hud._open_settings_panel()
	await process_frame
	hud._open_daily_popup()
	await process_frame
	check(hud.daily_popup.visible and not hud.settings_open and not hud.settings_panel.visible, "HUD : ouvrir le cadeau du jour referme les Paramètres")
	hud._close_daily_popup()
	await process_frame
	# Menu : 5 onglets, plus de Formation séparée ni d'onglet Employés (personnel dans la fiche pièce).
	check(GameHUD.TABS.size() == 5 and hud.tab_buttons.size() == 5, "HUD : menu à 5 onglets")
	var tab_ids: Array = []
	for entry in GameHUD.TABS:
		tab_ids.append(str(entry[0]))
	check(tab_ids == ["shop", "workbenches", "tools", "contracts", "system"], "HUD : onglets BOUTIQUE, ÉTABLIS, ÉQUIPEMENTS, CONTRATS, SYSTÈME")
	check(not hud.tab_buttons.has("employees"), "HUD : onglet EMPLOYÉS retiré (personnel embauché dans la fiche pièce)")
	check(not hud.tab_buttons.has("training"), "HUD : onglet FORMATION retiré (fusionné dans ÉQUIPEMENTS)")
	hud._set_menu_open(true)
	for tab_id in tab_ids:
		hud._switch_tab(tab_id)
		await process_frame
		check(hud.active_tab == tab_id and hud.rows_box.get_child_count() >= 2, "HUD : onglet %s affiche %d éléments" % [tab_id, hud.rows_box.get_child_count()])
		if tab_id == "shop":
			await process_frame
			var tabs_grid := hud.menu_panel.find_child("TabsGrid", true, false) as GridContainer
			check(tabs_grid.columns == GameHUD.WORKSHOP_TABS.size() and not hud.tab_buttons.contracts.visible and not hud.tab_buttons.system.visible and hud.menu_panel.size.y < hud.root.size.y * 0.6 and hud.menu_scroll.size.y >= hud.rows_box.get_combined_minimum_size().y - 1.0, "HUD : les trois onglets Atelier tiennent sur une ligne et la boutique laisse la vue libre")
	# Onglet Équipements : formations + outils réunis.
	hud._switch_tab("tools")
	await process_frame
	var grid_choices := hud.rows_box.find_child("Choices", true, false)
	check(grid_choices.get_child_count() == g.c.trainings.size() + g.c.tools.size(), "HUD : outils et formations dans la même grille")
	var tools_flat := ""
	for tile in grid_choices.get_children():
		var tile_key := str(tile.name)
		if not tile_key.begins_with("Choice_"):
			continue
		var btn := hud.rows_box.find_child(tile_key, true, false) as Button
		btn.pressed.emit()
		tools_flat += _staff_flat(hud.rows_box)
		check(hud.rows_box.find_children("Row_*", "", true, false).size() == 1, "HUD : une seule amélioration détaillée pour " + tile_key)
	check(tools_flat.contains("Formation Smartphones") and tools_flat.contains("Tournevis de précision") and not tools_flat.contains("Recherche"), "HUD : formations et outils accessibles sans onglet recherche")
	check(tools_flat.contains("Débloque : TV") and tools_flat.contains("Débloque : Smartwatch, Drone"), "HUD : catégories de chaque carte")
	# Personnel dans la fiche pièce : grades fixes, embauche et promotion depuis l'Accueil.
	hud.open_room("reception")
	hud.room_tabs["tech_hire"].pressed.emit()
	await process_frame
	await process_frame
	var staff_f := _staff_box(hud)
	check(staff_f != null and not hud.menu_open and hud.room_panel.visible, "HUD : le personnel s'affiche dans la fiche de l'Accueil, pas dans le menu")
	var emp_flat := _staff_flat(staff_f) + str(hud.room_tabs.cashier_hire.tooltip_text)
	check(emp_flat.to_upper().contains("APPRENTI") and emp_flat.to_upper().contains("HÔTE D'ACCUEIL") and not emp_flat.contains("niveau 1 → 2"), "HUD : personnel de la fiche affiché par grade (Apprenti, Hôte d'accueil) sans niveaux 1–10")
	var hire_btn := _card_child(staff_f, "Row_tech_hire", "EmployeeButton") as Button
	check(hire_btn != null and hire_btn.find_child("PriceLabel", true, false) == null, "HUD : boutons d'embauche de la fiche sans faux prix à 0 €")
	# Un employé embauché expose le prix de promotion ; un montant long doit rester contenu.
	check(g.hire_technician("tech_apprentice"), "HUD : Apprenti embauché pour tester le prix de promotion")
	hud._refresh_room_panel(true)
	hud.room_tabs["tech_promo_" + str(g.tech_employees()[0].id)].pressed.emit()
	await process_frame
	var staff_f2 := _staff_box(hud)
	var price_btn: Button = null
	for node in (staff_f2.find_children("EmployeeButton", "Button", true, false) if staff_f2 != null else []):
		if node.find_child("PriceLabel", true, false) != null:
			price_btn = node as Button
			break
	var promo_price := price_btn.find_child("PriceLabel", true, false) as Label if price_btn != null else null
	check(promo_price != null and not promo_price.clip_text and promo_price.get_minimum_size().x > 0.0, "HUD : prix de promotion non tronqué")
	if promo_price != null:
		promo_price.text = "2 500 €"
		await process_frame
		await process_frame
		var promo_btn_rect := price_btn.get_global_rect()
		var promo_price_rect := promo_price.get_global_rect()
		check(promo_price_rect.position.x >= promo_btn_rect.position.x - 0.5 and promo_price_rect.end.x <= promo_btn_rect.end.x + 0.5 and promo_price_rect.position.y >= promo_btn_rect.position.y - 0.5 and promo_price_rect.end.y <= promo_btn_rect.end.y + 0.5, "HUD : prix long contenu dans le bouton de promotion")
	var quality_row_ok := false
	for row in g.get_room_staff_rows("reception"):
		if str(row.get("key", "")).begins_with("tech_promo_"):
			quality_row_ok = str(row.get("subtitle", "")).contains("Qualité -3 % → 0 %")
	check(quality_row_ok, "HUD : qualité avant et après promotion")
	var rendered_emp_flat := ""
	if staff_f2 != null:
		for lbl in staff_f2.find_children("*", "Label", true, false):
			rendered_emp_flat += " " + (lbl as Label).text
	check(rendered_emp_flat.contains("Qualité -3 % → 0 %"), "HUD : la carte compare la qualité des deux grades")
	# Retour au menu pour la suite (Contrats, Système).
	hud._set_menu_open(true)
	await process_frame
	# Onglet Contrats : mission unique avec 3 récompenses.
	hud._switch_tab("contracts")
	await process_frame
	var ct_titles: Array = []
	for ch in hud.rows_box.get_children():
		if ch is Label:
			ct_titles.append((ch as Label).text)
		for lbl in ch.find_children("*", "Label", true, false):
			ct_titles.append((lbl as Label).text)
	var ct_flat := " | ".join(ct_titles)
	check(ct_flat.contains("Contrats terminés") and ct_flat.contains("Premiers pas") and ct_flat.contains("XP") and ct_flat.contains("rép."), "HUD : contrats = seule mission (argent, réputation, XP)")
	var saved_contracts := g.contracts_active.duplicate(true)
	g.contracts_active["contract_start"] = {"progress": 0, "remaining": 61.0}
	hud._rebuild_menu_rows()
	var timer_label: Label = hud._contract_timer_labels.get("contract_start")
	g._tick_contracts(2.0)
	hud._process(0.21)
	check(is_instance_valid(timer_label) and timer_label.text.contains("59 s"), "HUD : le décompte du contrat avance sans reconstruction du menu")
	g.contracts_active = saved_contracts
	# Onglet Système : plus de boost ni de passe.
	hud._switch_tab("system")
	await process_frame
	var sys_titles: Array = []
	for ch in hud.rows_box.get_children():
		for lbl in ch.find_children("*", "Label", true, false):
			sys_titles.append((lbl as Label).text)
	var sys_flat := " | ".join(sys_titles)
	check(not sys_flat.contains("Boost") and not sys_flat.contains("Passe") and not sys_flat.contains("Grille"), "HUD : menu Système sans boost, passe ni grille logique")
	check(not sys_flat.contains("OUTILS DE TEST") and not sys_flat.contains("Plein d'argent") and not sys_flat.contains("Pleine réputation"), "HUD : menu Système sans outils de test")
	hud._set_menu_open(false)
	await process_frame
	check(hud.menu_panel.mouse_filter == Control.MOUSE_FILTER_STOP, "HUD : le menu intercepte les clics intérieurs")
	hud._set_menu_open(true)
	await process_frame
	hud._unhandled_input(outside_click)
	check(not hud.menu_open and not hud.menu_panel.visible and not hud.blocks_world_input(), "HUD : clic hors du menu ferme le menu et déverrouille le monde")
	await process_frame
	# Panneau de pièce : module à achat unique, sans amélioration de niveau.
	TestHelpers.add_full_money(g)
	TestHelpers.add_full_reputation(g)
	hud.open_room("reception")
	await process_frame
	check(hud.room_panel.visible and hud.room_body.find_child("RoomBuyButton", true, false) != null, "HUD : panneau de l'Accueil de base avec bouton d'achat de module")
	check(hud.room_panel.mouse_filter == Control.MOUSE_FILTER_STOP, "HUD : la fiche pièce intercepte les clics intérieurs")
	hud._unhandled_input(outside_click)
	await process_frame
	check(not hud.room_panel.visible and hud.current_room_id == "", "HUD : clic hors de la fiche pièce ferme la fiche")
	hud._close_room_panel()
	await process_frame
	check(g.upgrade_shop(), "HUD : boutique améliorée pour le test")
	hud.open_room("main_workshop")
	await process_frame
	var preview := hud.room_body.find_child("RoomLockedPreview", true, false) as GameHUD.RoomPreviewCanvas
	check(preview != null and preview.texture != null and preview.texture.resource_path.ends_with("/main_workshop.png") and hud.room_tabs.is_empty() and hud.room_buy_button == null, "HUD : la fiche verrouillée de l'Atelier montre son aperçu 3D et oublie les modules de l'Accueil")
	var unlock_btn := hud.room_body.find_child("RoomUnlockButton", true, false) as Button
	check(unlock_btn != null and not unlock_btn.disabled, "HUD : pièce Atelier principal déblocable")
	if unlock_btn != null:
		unlock_btn.pressed.emit()
		await process_frame
		check(hud.room_body.find_child("RoomUnlockButton", true, false) == null, "HUD : le bouton disparaît immédiatement après la construction")
	check(g.unlocked_rooms.has("main_workshop"), "HUD : un appui construit la pièce Atelier principal")
	await process_frame
	var moved_bench := world.bench_visuals.get("bench_1") as Node3D
	var atelier_pos: Vector2 = g.slot_world_pos("bench_1")
	var passages_after_unlock := world.rooms_root.get_node_or_null("RoomPassages")
	check(moved_bench != null and g.slot_room_id("bench_1") == "main_workshop" and Vector2(moved_bench.position.x, moved_bench.position.z).distance_to(atelier_pos) < 0.05 and moved_bench.position.y > 0.1 and passages_after_unlock != null and passages_after_unlock.get_node_or_null("RoomPassage_reception_main_workshop") != null, "monde : construire l'Atelier déplace l'établi 1 dans l'Atelier et ouvre le portique Accueil↔Atelier")
	hud.open_room("reception")
	await process_frame
	hud._on_room_tab_selected("reception_counter")
	await create_timer(0.35).timeout
	var buy_btn := hud.room_body.find_child("RoomBuyButton", true, false) as Button
	check(buy_btn != null and not buy_btn.disabled, "HUD : module d'Accueil achetable")
	if buy_btn != null:
		buy_btn.pressed.emit()
		await process_frame
		buy_btn = hud.room_body.find_child("RoomBuyButton", true, false) as Button
		if buy_btn != null:
			buy_btn.pressed.emit()
			await process_frame
	check(g.is_room_item_purchased("reception", "reception_counter"), "HUD : un seul appui installe le module")
	hud._on_room_tab_selected("reception_counter")
	await process_frame
	buy_btn = hud.room_body.find_child("RoomBuyButton", true, false) as Button
	check(buy_btn != null and buy_btn.disabled and g.is_room_item_purchased("reception", "reception_counter"), "HUD : module installé non améliorable (achat unique)")
	var room_flat := ""
	for lbl in hud.room_body.find_children("*", "Label", true, false):
		room_flat += " " + (lbl as Label).text
	check(not room_flat.contains("AMÉLIORER") and not room_flat.contains("NIVEAU MAX"), "HUD : panneau de pièce sans amélioration de module")
	hud._close_room_panel()
	await process_frame
	hud.open_room("storage")
	await process_frame
	var storage_req := hud.room_body.find_child("RoomLockedRequirements", true, false)
	var player_req_ok := false
	if storage_req != null:
		for box in storage_req.find_children("*", "HBoxContainer", true, false):
			if box.tooltip_text == "Niveau de joueur requis : 2":
				var glyph_node: Node = box.get_child(0)
				player_req_ok = str(glyph_node.get("kind")) == "level" and box.get_child(1).tooltip_text == "Niveau de joueur requis : 2"
	check(player_req_ok, "HUD : prérequis niveau joueur avec icône et infobulle")
	hud._close_room_panel()
	await process_frame
	# Popups cadeau et hors ligne simplifiés.
	hud._open_daily_popup()
	await process_frame
	check(hud.daily_popup.visible and not hud.help_popup.visible and hud.top_bar.visible, "HUD : popup cadeau s'ouvre sans masquer la barre")
	hud._close_daily_popup()
	await process_frame
	check(not hud.daily_popup.visible, "HUD : popup cadeau se ferme")
	g.last_offline_summary = {"repairs": 12, "clients": 12, "money": 420.0, "reputation": 9.6, "xp": 48, "elapsed": 45.0, "staffed_benches": 1}
	g._pending_offline_text = "Hors ligne (45 s) : 12 réparations"
	hud._open_offline_popup()
	await process_frame
	var off_flat := ""
	for lbl in hud.offline_popup.find_children("*", "Label", true, false):
		off_flat += " " + (lbl as Label).text
	check(hud.offline_popup.visible and off_flat.contains("Réparations terminées") and off_flat.contains("12") and off_flat.contains("45 s") and not off_flat.contains("0 min"), "HUD : popup hors ligne affiche les réparations et une durée lisible (45 s)")
	check(not off_flat.contains("Passe") and not off_flat.to_lower().contains("boost") and not off_flat.contains("passe") and off_flat.contains("Récompenses déjà créditées"), "HUD : popup hors ligne sans passe ni boost")
	check(hud.offline_dismiss_button != null and hud.offline_dismiss_button.text == "CONTINUER", "HUD : rapport de retour propose de fermer sans nouvelle récupération")
	hud._on_offline_dismiss_pressed()
	await process_frame
	check(not hud.offline_popup.visible and g.last_offline_summary.is_empty(), "HUD : rapport de retour fermé et soldé")
	# Revenu du jour : gains, achats, remise à zéro.
	g.day_income = 0.0
	g.day_income_day = g._today_number()
	g._add_money_no_notify(120.0)
	g._add_money_no_notify(-45.0)
	hud._refresh_top_bar()
	check(hud.income_label != null and hud.income_label.text.ends_with("€/min") and g.current_day_income() > 0.0, "HUD : bénéfice estimé par minute affiché (%s)" % hud.income_label.text)
	# Monde : débloquer une pièce reconstruit son nœud sans casser les identifiants.
	var before_rooms := world.room_nodes.size()
	var storage_node_before := world.room_nodes.get("storage") as Node
	g.shop_level_index = maxi(g.shop_level_index, 2)
	g.xp = 100
	g.level = g.level_from_xp(g.xp)
	g.money = 1000000.0
	g.reputation = 1000000.0
	var storage_unlocked := g.unlock_room("storage")
	await process_frame
	var storage_node_after := world.room_nodes.get("storage") as Node
	check(storage_unlocked and world.room_nodes.size() == before_rooms and world.room_nodes.has("storage") and storage_node_after != null and storage_node_after != storage_node_before and str(storage_node_after.name) == "Room_storage", "monde : déblocage de la Réserve reconstruit le nœud du même identifiant")
	# Paramètres : sauvegarde immédiate puis réinitialisation confirmée (sauvegarde de test dédiée).
	hud._open_settings_panel()
	await process_frame
	var before_reset_rooms: int = g.unlocked_rooms.size()
	hud.settings_save_button.pressed.emit()
	await process_frame
	check(FileAccess.file_exists(TycoonGame.save_path) and _toast_count_containing(hud, "Partie sauvegardée") > 0, "Paramètres : sauvegarde immédiate écrite")
	hud.settings_reset_button.pressed.emit()
	check(hud.settings_armed and hud.settings_confirm_panel.visible and hud.settings_confirm_ok != null and hud.settings_confirm_ok.text == "EFFACER ET RECOMMENCER", "Paramètres : premier clic arme la réinitialisation")
	hud.settings_confirm_ok.pressed.emit()
	await process_frame
	check(not hud.settings_open and not hud.settings_panel.visible and not hud.settings_armed and g.repairs_completed == 0 and g.shop_level_index == 0 and g.unlocked_rooms.size() == 1 and before_reset_rooms > 1, "Paramètres : réinitialisation confirmée relance la partie et ferme le panneau")
	check(not FileAccess.file_exists(TycoonGame.save_path), "Paramètres : réinitialisation efface la sauvegarde de test")
	hud.queue_free()
	world.queue_free()
	g.queue_free()
	await process_frame
	_clean_saves()


func _test_world_p1_fixes() -> void:
	print("[4a] Monde P1 : file, collisions, météo, nuit, visages, cadrage, mobilier")
	_clean_saves()
	# ── File d'attente : ligne droite FIFO et compaction ──
	var qpts := GameContent.queue_points()
	var line_ok := qpts.size() == TycoonGame.QUEUE_SPOTS
	for i in qpts.size():
		var p: Vector3 = qpts[i]
		if absf(p.z - float((qpts[0] as Vector3).z)) > 0.01 or p.x >= 0.0:
			line_ok = false
		if i > 0 and float((qpts[i - 1] as Vector3).x) - p.x < 0.65:
			line_ok = false
		if p.z > -4.85 or p.z < -5.70 or p.x > -2.0 or p.x < -6.9:
			line_ok = false
		if Rect2(-1.9, -2.96, 3.8, 1.18).has_point(Vector2(p.x, p.z)):
			line_ok = false
	check(line_ok, "accueil — file sur le parvis, six places espacées hors de l’entrée")
	var stations_ok := true
	var station_pts: Array = []
	for i in 4:
		station_pts.append(GameContent.cashier_stand_point(i))
	for i in 12:
		station_pts.append(GameContent.tech_counter_point(i))
	for i in station_pts.size():
		var a: Vector3 = station_pts[i]
		if Rect2(-1.68, -2.74, 3.36, 0.76).has_point(Vector2(a.x, a.z)):
			stations_ok = false
		for j in range(i + 1, station_pts.size()):
			var b: Vector3 = station_pts[j]
			if Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) < 0.42:
				stations_ok = false
				print("  postes trop proches : %d/%d %s %s" % [i, j, str(a), str(b)])
	check(stations_ok, "accueil : %d postes caissiers/techniciens distincts derrière le comptoir" % station_pts.size())
	var g := TycoonGame.new()
	g.setup(881)
	g.start_fresh(false)
	var dev_q := str(g.c.devices[0].id)
	var seat_count := g.active_seats()
	for i in seat_count:
		var cs := _make_test_customer("q_seat_%d" % i, dev_q)
		cs["place"] = g._reserve_place()
		g.customers.append(cs)
	var qcusts: Array = []
	for i in 4:
		var cq := _make_test_customer("q_wait_%d" % i, dev_q)
		cq["place"] = g._reserve_place()
		g.customers.append(cq)
		qcusts.append(cq)
	var fifo_ok := true
	for i in 4:
		var pl: Dictionary = (qcusts[i] as Dictionary).get("place", {})
		if str(pl.get("kind", "")) != "queue" or int(pl.get("index", -1)) != i:
			fifo_ok = false
	check(seat_count == 3 and fifo_ok, "file : les nouveaux clients s'ajoutent en fin de file (indices 0..3)")
	var by_id: Dictionary = {}
	for c in g.customers:
		by_id[str(c.id)] = c
	by_id["q_wait_0"]["place"] = {"kind": "queue", "index": 3}
	by_id["q_wait_1"]["place"] = {"kind": "queue", "index": 0}
	by_id["q_wait_2"]["place"] = {"kind": "queue", "index": 2}
	by_id["q_wait_3"]["place"] = {"kind": "queue", "index": 1}
	g._normalize_customer_places()
	var compact_ok := true
	for pair in [["q_wait_1", 0], ["q_wait_3", 1], ["q_wait_2", 2], ["q_wait_0", 3]]:
		var cc: Dictionary = by_id[str(pair[0])]
		var p2: Dictionary = cc.get("place", {})
		if str(p2.get("kind", "")) != "queue" or int(p2.get("index", -1)) != int(pair[1]):
			compact_ok = false
	check(compact_ok, "file : normalisation compacte les places dans l'ordre FIFO")
	g._remove_customer_internal("q_seat_0", "served")
	by_id.clear()
	for c in g.customers:
		by_id[str(c.id)] = c
	var promoted: Dictionary = by_id.get("q_wait_1", {})
	var promoted_place: Dictionary = promoted.get("place", {})
	var promote_ok := str(promoted_place.get("kind", "")) == "seat" and int(promoted_place.get("index", -1)) == 0
	for pair in [["q_wait_3", 0], ["q_wait_2", 1], ["q_wait_0", 2]]:
		var cc2: Dictionary = by_id.get(str(pair[0]), {})
		var p3: Dictionary = cc2.get("place", {})
		if str(p3.get("kind", "")) != "queue" or int(p3.get("index", -1)) != int(pair[1]):
			promote_ok = false
	check(promote_ok, "file : siège libéré → premier client promu, les suivants avancent sans trou")
	var extra := _make_test_customer("q_new", dev_q)
	extra["place"] = g._reserve_place()
	check(str(extra.get("place", {}).get("kind", "")) == "queue" and int(extra.get("place", {}).get("index", -1)) == 3, "file : nouvel arrivant placé derrière le dernier (index 3)")
	g.delete_save_files()
	g.free()

	# ── Monde P1 : collisions, météo, nuit, visages, mobilier ──
	var gw := TycoonGame.new()
	gw.name = "P1WorldGame"
	root.add_child(gw)
	gw.setup(882)
	gw.start_fresh(false)
	var world := ShopWorld.new()
	world.name = "P1World"
	root.add_child(world)
	world.setup(gw)
	await process_frame
	await process_frame
	var walker := CharacterVisual.new("customer", 12, false)
	world.customers_root.add_child(walker)
	walker.global_position = GameContent.DOOR_INSIDE
	var north_target := Vector3(0.4, 0.0, 3.50)
	var path_clean := true
	var arrived_c := false
	for step in 1200:
		arrived_c = world._customer_walk(walker, north_target, 1.0 / 30.0, 3.55)
		var wp := walker.global_position
		if Rect2(-1.80, -2.88, 3.60, 1.02).has_point(Vector2(wp.x, wp.z)):
			path_clean = false
		if arrived_c:
			break
	check(arrived_c and walker.global_position.distance_to(north_target) < 0.09, "collisions : le client atteint le siège nord derrière le comptoir (reste %.2f m)" % walker.global_position.distance_to(north_target))
	check(path_clean, "collisions : le trajet contourne le comptoir sans entrer dedans")
	var ta := CharacterVisual.new("customer", 4, false)
	var tb := CharacterVisual.new("customer", 6, true)
	world.customers_root.add_child(ta)
	world.customers_root.add_child(tb)
	ta.global_position = Vector3(2.2, 0.0, -1.2)
	tb.global_position = Vector3(4.4, 0.0, -1.2)
	var min_dist := 99.0
	for step in 300:
		world._move_character(ta, Vector3(4.4, 0.0, -1.2), 1.0 / 30.0, 2.4)
		world._move_character(tb, Vector3(2.2, 0.0, -1.2), 1.0 / 30.0, 2.4)
		var dd := Vector2(ta.global_position.x - tb.global_position.x, ta.global_position.z - tb.global_position.z).length()
		min_dist = minf(min_dist, dd)
	check(min_dist >= 0.38, "collisions : deux personnages ne se superposent pas en se croisant (min %.2f m)" % min_dist)
	# Guichet : un client dont la réparation est finie reste à sa place tant qu'un employé
	# ne l'a pas pris en charge ; seul le client affecté se rend au comptoir.
	var chk_id := "cust_p1_checkout"
	var chk_cust := _make_test_customer(chk_id, str(gw.c.devices[0].id))
	chk_cust.intake_complete = true
	chk_cust.checkout_pending = true
	chk_cust.checkout_ready = true
	chk_cust.checkout_timer = 0.0
	chk_cust.place = {"kind": "seat", "index": 0}
	gw.customers.append(chk_cust)
	gw.bench_completed["bench_1"] = {"job_id": "job_p1_chk", "customer_id": chk_id, "device_id": str(gw.c.devices[0].id), "base_time": 10.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "completed"}
	var wait_info: Dictionary = gw.customer_target_info(chk_cust)
	var seat0: Vector3 = GameContent.seat_points()[0].pos
	check(wait_info.point == seat0 and bool(wait_info.seated) and not bool(wait_info.get("counter", false)), "guichet : client en attente d'encaissement non affecté reste à son siège")
	var chk_entry: Dictionary = world._ensure_customer_visual(chk_cust, true)
	world.customer_vis[chk_id]["entered"] = true
	world._process_customers(0.05)
	check(not gw.customer_at_counter.has(chk_id), "guichet : client en attente non affecté n'est pas compté au comptoir")
	gw._assign_checkouts()
	var go_info: Dictionary = gw.customer_target_info(chk_cust)
	var chk_slot := int(gw.checkouts[0].get("slot", 0)) if not gw.checkouts.is_empty() else 0
	var chk_point: Vector3 = GameContent.counter_service_point(chk_slot)
	check(gw.checkouts.size() == 1 and go_info.point == chk_point and bool(go_info.get("counter", false)), "guichet : seul le client pris en charge vise son poste de comptoir (poste %d)" % chk_slot)
	var svc_unique := true
	for si in 4:
		var svc_pos := GameContent.counter_service_point(si)
		if world._actor_blocked(svc_pos) or Vector2(svc_pos.x, svc_pos.z).distance_to(Vector2(qpts[0].x, qpts[0].z)) < 0.44:
			svc_unique = false
		for sj in range(si + 1, 4):
			var svc_other := GameContent.counter_service_point(sj)
			if Vector2(svc_pos.x, svc_pos.z).distance_to(Vector2(svc_other.x, svc_other.z)) < 0.7:
				svc_unique = false
	check(svc_unique, "guichet : 4 postes de service distincts devant le comptoir, hors obstacle et de la file")
	var chk_node: CharacterVisual = chk_entry.get("node", null) as CharacterVisual
	var chk_at_counter := false
	var chk_steps := 0
	for step in 300:
		world._process_customers(1.0 / 30.0)
		chk_steps = step + 1
		if gw.customer_at_counter.has(chk_id):
			chk_at_counter = true
			break
	check(chk_at_counter and chk_node != null and Vector2(chk_node.global_position.x - chk_point.x, chk_node.global_position.z - chk_point.z).length() < 0.09, "guichet : le client pris en charge rejoint son poste et y est compté (%.1f s)" % (chk_steps / 30.0))
	gw._remove_customer_internal(chk_id, "served")
	check(chk_node != null and chk_node.has_meta("leaving"), "sortants : le client retiré est marqué sortant dès sa sortie")
	gw.bench_completed.erase("bench_1")
	# Clients sortants : ils ne bloquent plus personne et ne sont plus poussés.
	var stayer := CharacterVisual.new("customer", 22, false)
	var leaver := CharacterVisual.new("customer", 21, false)
	world.customers_root.add_child(stayer)
	world.customers_root.add_child(leaver)
	stayer.global_position = Vector3(5.5, 0.0, 2.5)
	leaver.global_position = Vector3(5.65, 0.0, 2.5)
	leaver.set_meta("leaving", true)
	var stay_next := Vector3(5.5, 0.0, 2.5)
	var block_free := world._separate_actor(stayer, stay_next) == stay_next
	var leave_free := world._separate_actor(leaver, stay_next) == stay_next
	stayer.queue_free()
	leaver.queue_free()
	check(block_free and leave_free, "collisions : un client sortant ne bloque personne et n'est pas poussé")
	# Client encore dehors : il rejoint le hall sans être poussé ni bloquer les autres.
	var entrant := CharacterVisual.new("customer", 24, false)
	var inside_node := CharacterVisual.new("customer", 25, false)
	world.customers_root.add_child(entrant)
	world.customers_root.add_child(inside_node)
	entrant.global_position = Vector3(0.0, 0.0, -5.6)
	inside_node.global_position = Vector3(0.0, 0.0, -5.1)
	entrant.set_meta("entering", true)
	var entrant_next := Vector3(0.05, 0.0, -5.35)
	var inside_next := Vector3(0.0, 0.0, -5.1)
	var entrant_free := world._separate_actor(entrant, entrant_next) == entrant_next
	var inside_free := world._separate_actor(inside_node, inside_next) == inside_next
	entrant.queue_free()
	inside_node.queue_free()
	check(entrant_free and inside_free, "collisions : un client encore dehors n'est ni poussé ni bloquant")
	# Garde-fou : un acteur déjà dans un obstacle sort par le bord le plus proche, sans le traverser.
	var escaper := CharacterVisual.new("customer", 23, false)
	world.customers_root.add_child(escaper)
	escaper.global_position = Vector3(0.0, 0.0, -2.4)
	var escaped := false
	for step in 120:
		world._move_character(escaper, Vector3(0.0, 0.0, 3.5), 1.0 / 30.0, 3.55)
		if not world._actor_blocked(escaper.global_position):
			escaped = true
			break
	var escaped_z := escaper.global_position.z
	escaper.queue_free()
	check(escaped and escaped_z < -2.9, "collisions : un acteur déjà dans le comptoir sort par le bord le plus proche (z=%.2f)" % escaped_z)
	# Météo : module Godot dédié (pluie GPUParticles3D, nappe de brume masquée, éclair Tween).
	var wx: WeatherSystem = world.weather
	var rects: Array = wx.interior_rects()
	var interior_ok := wx != null and rects.size() == 9 and wx.is_inside_interior(5.0, -7.8) and wx.is_inside_interior(0.0, 0.0) and wx.is_inside_interior(14.0, 0.0) and wx.is_inside_interior(14.0, 8.0) and not wx.is_inside_interior(0.0, -7.2) and not wx.is_inside_interior(-14.0, 0.0)
	for room in gw.c.rooms:
		var rp: Vector2 = room.pos
		if bool(room.get("exterior", false)):
			if wx.is_inside_interior(rp.x, rp.y):
				interior_ok = false
		elif not wx.is_inside_interior(rp.x, rp.y):
			interior_ok = false
	check(interior_ok, "météo — les huit pièces et le salon d’attente sont abrités, les parkings restent dehors")
	check(wx != null and wx.interior_mask_value(0.0, 0.0) > 0.5 and wx.interior_mask_value(14.0, 0.0) > 0.5 and wx.interior_mask_value(0.0, -7.2) < 0.5 and wx.puddle_nodes.size() >= 8 and wx.wet_root != null, "météo : masque strictement intérieur sous les toits et sols humides prêts")
	var puddles_outside := true
	for pn in wx.puddle_nodes:
		var pmi := pn as Node3D
		if pmi == null or wx.is_inside_interior(pmi.position.x, pmi.position.z):
			puddles_outside = false
	check(puddles_outside, "météo : toutes les flaques restent hors des pièces intérieures (%d)" % wx.puddle_nodes.size())
	var mask_tex: Texture2D = wx.rain_material.get_shader_parameter("mask_texture")
	var rain_ok: bool = wx.rain_particles is GPUParticles3D and wx.rain_particles.process_material is ParticleProcessMaterial and wx.rain_particles.draw_pass_1 is BoxMesh and (wx.rain_particles.draw_pass_1 as BoxMesh).material == wx.rain_material and mask_tex != null and wx.rain_material.shader != null and wx.rain_material.shader.code.contains("discard") and wx.rain_particles.local_coords == false
	check(rain_ok, "pluie : GPUParticles3D + ParticleProcessMaterial et masque texture des pièces actif")
	var rain_mesh := wx.rain_particles.draw_pass_1 as BoxMesh
	check(wx.rain_particles.amount == WeatherSystem.RAIN_AMOUNT and WeatherSystem.RAIN_AMOUNT <= 650 and rain_mesh != null and rain_mesh.size.x <= 0.02 and rain_mesh.size.y <= 0.7 and wx.rain_splashes is GPUParticles3D and wx.rain_splashes.draw_pass_1 is PlaneMesh and wx.rain_splash_material != null and wx.rain_splash_material.shader != null and wx.rain_splash_material.get_shader_parameter("mask_texture") == mask_tex, "pluie allégée : %d gouttes fines et courtes, éclaboussures masquées par le même masque" % wx.rain_particles.amount)
	var layer_ok: bool = wx.fog_layer is MeshInstance3D and wx.fog_layer.mesh is PlaneMesh and wx.fog_layer_mat != null and wx.fog_layer_mat.shader != null and wx.fog_layer_mat.shader.code.contains("discard") and wx.fog_layer_mat.shader.code.contains("mask_texture") and wx.fog_layer_mat.get_shader_parameter("mask_texture") == mask_tex and wx.fog_layer_mat.get_shader_parameter("noise_tex") != null and not wx.fog_layer.visible
	check(layer_ok, "brouillard : nappe de brume au sol prête, même masque des pièces que la pluie, bruit lié")
	wx.apply(GameContent.WEATHER_FOG, true)
	var fog_alpha := float(wx.fog_layer_mat.get_shader_parameter("alpha_mul"))
	check(wx.current_id == GameContent.WEATHER_FOG and wx.fog_layer.visible and fog_alpha > 0.9 and not wx.rain_particles.visible and not wx.rain_particles.emitting and not wx.wet_root.visible and wx.wet_strength() <= 0.001, "brouillard : nappe de brume visible hors des pièces (alpha %.2f), pluie et sol humide coupés" % fog_alpha)
	wx.apply(GameContent.WEATHER_RAIN, true)
	var puddle_wet_mul := 0.0
	if not wx.puddle_nodes.is_empty():
		var p_first := wx.puddle_nodes[0] as MeshInstance3D
		if p_first != null and p_first.material_override is ShaderMaterial:
			puddle_wet_mul = float((p_first.material_override as ShaderMaterial).get_shader_parameter("wet_mul"))
	check(not wx.fog_layer.visible and wx.rain_particles.emitting and wx.rain_particles.visible and wx.rain_particles.amount_ratio > 0.5 and wx.rain_splashes.visible and wx.wet_strength() > 0.5 and wx.wet_root.visible and puddle_wet_mul > 0.5, "pluie : brouillard masqué, pluie/éclaboussures actives, flaques et sol humide révélés (wet %.2f)" % wx.wet_strength())
	wx.apply(GameContent.WEATHER_STORM, true)
	check(wx.current_id == GameContent.WEATHER_STORM and wx.rain_particles.visible and wx.lightning.light_energy == 0.0 and wx.wet_strength() > 0.5 and wx.wet_root.visible, "orage : pluie active, sol humide visible, éclair armé")
	wx.trigger_lightning(1.0)
	check(wx.lightning.light_energy > 0.25, "orage : éclair déclenché par Tween (énergie %.2f)" % wx.lightning.light_energy)
	wx.apply(GameContent.WEATHER_CLEAR, true)
	check(not wx.rain_particles.visible and not wx.fog_layer.visible and wx.lightning.light_energy == 0.0 and not wx.wet_root.visible and wx.wet_strength() <= 0.001, "temps clair : aucun effet météo actif, sol humide masqué")
	wx.apply(GameContent.WEATHER_RAIN, false)
	check(wx.rain_particles.emitting and not wx.rain_particles.visible and wx.rain_material.get_shader_parameter("alpha_mul") == 0.0 and wx.wet_strength() <= 0.001, "météo : fondu progressif au changement d'état")
	wx.apply(GameContent.WEATHER_CLEAR, true)
	# Éclairage des pièces et des personnages la nuit.
	gw.unlocked_rooms["storage"] = true
	world._on_room_updated("storage")
	await process_frame
	var storage_root := world.room_nodes.get("storage") as Node3D
	var storage_light := storage_root.get_node_or_null("RoomLight") as OmniLight3D if storage_root != null else null
	gw.set_time_of_day("day")
	world._apply_time_of_day("day", true)
	var day_tint: Color = world._character_tint
	var worker: CharacterVisual = world.workers.values()[0] if not world.workers.is_empty() else null
	var day_actor_tint: Color = worker.get_light_tint() if worker != null else Color.WHITE
	var day_room_energy: float = storage_light.light_energy if storage_light != null else 0.0
	var day_base_energy: float = world.interior_light.light_energy if world.interior_light != null else 0.0
	gw.set_time_of_day("night")
	world._apply_time_of_day("night", true)
	var night_tint: Color = world._character_tint
	var night_actor_tint: Color = worker.get_light_tint() if worker != null else Color.WHITE
	var night_fill := worker.get_node_or_null("NightFill") as OmniLight3D if worker != null else null
	var night_room_energy: float = storage_light.light_energy if storage_light != null else 0.0
	var night_base_energy: float = world.interior_light.light_energy if world.interior_light != null else 0.0
	check(worker != null and day_tint.get_luminance() > night_tint.get_luminance() + 0.08 and day_actor_tint.is_equal_approx(day_tint) and night_actor_tint.is_equal_approx(night_tint), "nuit : teinte d'ambiance de la scène transmise aux personnages (jour %.2f → nuit %.2f)" % [day_actor_tint.get_luminance(), night_actor_tint.get_luminance()])
	check(storage_light != null and night_room_energy > day_room_energy + 0.05 and night_base_energy > day_base_energy + 0.05 and night_fill != null and night_fill.visible and night_fill.light_energy > 0.1, "nuit : lumières des pièces renforcées (RoomLight %.2f → %.2f) et appoint chaud sur les personnages" % [day_room_energy, night_room_energy])
	# La couleur de la brume suit l'heure du jour, même quand la nappe est masquée.
	var night_fog_raw = wx.fog_layer_mat.get_shader_parameter("fog_color")
	var night_fog: Color = night_fog_raw if night_fog_raw is Color else Color.BLACK
	var expected_night_fog: Color = world._time_mode_params("night")["fog_col"]
	check(wx.current_id == GameContent.WEATHER_CLEAR and night_fog.is_equal_approx(expected_night_fog) and night_fog.get_luminance() > 0.2, "brouillard : couleur de la nappe accordée à la nuit (luminance %.2f)" % night_fog.get_luminance())
	world._ensure_customer_visual({"id": "cust_p1_tint", "female": false}, false)
	var tinted: CharacterVisual = null
	if world.customer_vis.has("cust_p1_tint"):
		tinted = world.customer_vis["cust_p1_tint"].get("node", null) as CharacterVisual
	var new_tint := Color.WHITE
	if tinted != null:
		new_tint = tinted.get_light_tint()
	check(tinted != null and new_tint.is_equal_approx(night_tint), "nuit : un client créé de nuit reçoit la teinte nocturne")
	# Personnages originaux modulaires (CharacterKit) : aucun GLB APK au runtime.
	var kit_core_ok := true
	var kit_layout_ok := true
	var kit_anim_ok := true
	var kit_lit_ok := true
	var kit_facets_ok := true
	var max_actor_triangles := 0
	var shared_head: Mesh
	for role_key in CharacterKit.ROLES:
		for is_f in [false, true]:
			var actor := CharacterVisual.new(str(role_key), 4, bool(is_f))
			var tags: Array = actor.kit_modules
			if tags.size() < 7 or str(tags[0]) != "body" or str(tags[1]) != "legs" or str(tags[2]) != "torso" or str(tags[3]) != "arms" or str(tags[4]) != "head" or str(tags[5]) != "face":
				kit_core_ok = false
			if actor.rig == null or str(actor.rig.name) != "Rig":
				kit_core_ok = false
			for node_name in ["Torso", "Outfit", "Head", "Face", "EyeL", "EyeR", "Hair", "LegL", "LegR", "ArmL", "ArmR"]:
				if actor.rig == null or actor.rig.find_child(node_name, true, false) == null:
					kit_core_ok = false
			var has_hair_tag := false
			for tag in tags:
				if str(tag).begins_with("hair:"):
					has_hair_tag = true
			if not has_hair_tag:
				kit_core_ok = false
			var expected_outfit := "outfit:" + str(role_key) if str(role_key) in ["tech", "manager", "cashier"] else "outfit:%s:4" % str(role_key)
			if not tags.has(expected_outfit) or actor.rig == null or actor.rig.find_children("*", "MeshInstance3D", true, false).size() < 20:
				kit_core_ok = false
			if actor._eye_roots.size() != 2 or actor.arm_pivots.size() != 2 or actor.leg_pivots.size() != 2 or actor.head_root == null or actor.donut == null or actor.rig.find_children("Apk*", "Node3D", true, false).size() > 0:
				kit_layout_ok = false
			var head_mesh := actor.rig.find_child("HeadMesh", true, false) as MeshInstance3D
			if head_mesh == null or not head_mesh.mesh is ArrayMesh:
				kit_facets_ok = false
			elif shared_head == null:
				shared_head = head_mesh.mesh
			elif shared_head != head_mesh.mesh:
				kit_facets_ok = false
			var triangles := 0
			for mesh_node in actor.rig.find_children("*", "MeshInstance3D", true, false):
				var mesh := (mesh_node as MeshInstance3D).mesh
				if mesh != null:
					triangles += int(mesh.get_faces().size() / 3.0)
				var mat := (mesh_node as MeshInstance3D).material_override as StandardMaterial3D
				if mat == null or mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
					kit_lit_ok = false
			max_actor_triangles = maxi(max_actor_triangles, triangles)
			if str(role_key) == "tech" and (actor.rig.find_child("HardHat", true, false) == null or actor.rig.find_child("Badge", true, false) == null):
				kit_layout_ok = false
			if str(role_key) == "manager" and (actor.rig.find_child("Cap", true, false) == null or actor.rig.find_child("ManagerBadge", true, false) == null):
				kit_layout_ok = false
			if str(role_key) == "cashier" and (actor.rig.find_child("Apron", true, false) == null or actor.rig.find_child("Headset", true, false) == null):
				kit_layout_ok = false
			var arm_before: float = actor.arm_pivots[0].rotation.x
			actor.animate(0.2, true, false, false, 3.0)
			var arm_moved: bool = absf(actor.arm_pivots[0].rotation.x - arm_before) > 0.01
			actor.animate(0.2, false, false, true)
			var seated_ok: bool = actor.leg_pivots[0].rotation.x > 1.0 and actor.rig.position.y < -0.05
			seated_ok = seated_ok and tags.has("knees") and actor.knee_pivots.size() == 2
			for i in actor.knee_pivots.size():
				var foot_angle: float = actor.leg_pivots[i].rotation.x + actor.knee_pivots[i].rotation.x
				seated_ok = seated_ok and absf(foot_angle) < 0.2 and actor.knee_pivots[i].has_node("Sole")
			actor.animate(0.2, false, true, false)
			var work_ok: bool = actor.arm_pivots[0].rotation.x > 0.4 and is_zero_approx(actor.knee_pivots[0].rotation.x)
			if not arm_moved or not seated_ok or not work_ok:
				kit_anim_ok = false
			actor.free()
	check(kit_facets_ok and max_actor_triangles > 0 and max_actor_triangles < 5000, "personnages low poly — tête à facettes partagée et moins de 5 000 triangles par modèle testé")
	check(kit_core_ok, "personnages : base originale modulaire construite pour les 5 rôles (homme/femme) — modules nommés Torso/Outfit/Head/Face/Hair/LegL/LegR/ArmL/ArmR")
	check(kit_layout_ok and kit_lit_ok, "personnages : 2 yeux, 2 bras, 2 jambes, tête et donut ; tenues de rôle nommées (HardHat/Badge, Cap/ManagerBadge, Apron/Headset) ; matériaux StandardMaterial3D éclairés par la scène ; aucun nœud APK")
	check(kit_anim_ok, "personnages : animation par pivots (marche, position assise, travail) sur le rig original")
	var apk_api_clean := not FileAccess.file_exists("res://scripts/apk_asset_library.gd") and not FileAccess.file_exists("res://shaders/character_pose.gdshader")
	for method_info in load("res://scripts/character_visual.gd").get_script_method_list():
		var mname := str(method_info.name)
		if mname.contains("apk") or mname.contains("pose") or mname.contains("face"):
			apk_api_clean = false
	check(apk_api_clean, "personnages : API GLB/shader APK et ApkAssetLibrary retirées (aucune dépendance APK runtime)")
	var seen_tags := {}
	var deterministic := true
	var hair_m_seen := {}
	var hair_f_seen := {}
	for s in 40:
		for is_f in [false, true]:
			var a1 := CharacterVisual.new("customer", s, bool(is_f))
			var a2 := CharacterVisual.new("customer", s, bool(is_f))
			var a1_count := a1.rig.find_children("*", "MeshInstance3D", true, false).size()
			var a2_count := a2.rig.find_children("*", "MeshInstance3D", true, false).size()
			if a1.kit_modules != a2.kit_modules or a1_count != a2_count:
				deterministic = false
			for tag in a1.kit_modules:
				seen_tags[str(tag)] = true
				if str(tag).begins_with("hair:"):
					if bool(is_f):
						hair_f_seen[str(tag)] = true
					else:
						hair_m_seen[str(tag)] = true
			a1.free()
			a2.free()
	for s in 4:
		for is_f in [false, true]:
			for role_key in ["tech", "manager", "cashier", "pedestrian"]:
				var rv := CharacterVisual.new(str(role_key), s, bool(is_f))
				for tag in rv.kit_modules:
					seen_tags[str(tag)] = true
				rv.free()
	check(deterministic, "personnages : même graine et même rôle donnent le même kit (modules et maillages identiques)")
	var required_tags := ["outfit:tech", "outfit:manager", "outfit:cashier", "outfit:customer:0", "outfit:customer:1", "outfit:customer:2", "outfit:customer:3", "outfit:customer:4", "apron", "hi_vis", "badge", "hat:hardhat", "hat:cap", "hat:beanie", "headset", "headphones", "glasses:1", "glasses:2", "beard:1", "beard:2", "backpack", "bag", "skirt", "bow"]
	var missing_tags: Array = []
	for tag in required_tags:
		if not seen_tags.has(tag):
			missing_tags.append(tag)
	var all_hair_seen := true
	for hs in CharacterKit.HAIR_STYLES_M:
		if not hair_m_seen.has("hair:" + str(hs)):
			all_hair_seen = false
	for hs in CharacterKit.HAIR_STYLES_F:
		if not hair_f_seen.has("hair:" + str(hs)):
			all_hair_seen = false
	check(missing_tags.is_empty() and all_hair_seen and CharacterKit.ROLES.size() == 5, "personnages : variantes modulaires couvertes (tenues, casques, lunettes, barbes, sacs, jupes, nœuds, 6 coiffures homme et 6 femme)%s" % ("" if missing_tags.is_empty() else " — manquants : " + ", ".join(missing_tags)))
	var fc2 := CharacterVisual.new("customer", 4, false)
	var proc_blink_ok := false
	if fc2._eye_roots.size() == 2:
		var pe := fc2._eye_roots[0] as Node3D
		var poff := float(fc2._seed % 7) * 0.41
		fc2._blink_time = -poff
		fc2._process(0.0)
		var closed_scale: float = pe.scale.y if pe != null and is_instance_valid(pe) else -1.0
		fc2._blink_time = 1.0 - poff
		fc2._process(0.0)
		proc_blink_ok = pe != null and is_instance_valid(pe) and absf(closed_scale - 0.14) < 0.001 and absf(pe.scale.y - 1.0) < 0.001
	check(proc_blink_ok, "personnages : clignement des yeux du visage (échelle écrasée puis rouverte)")
	fc2.set_donut(0.5, Color(0.2, 0.8, 0.4), true)
	var donut_shown: bool = fc2.donut != null and fc2.donut.visible and is_equal_approx(float(fc2.donut_mat.get_shader_parameter("progress")), 0.5)
	fc2.set_donut(0.0, Color.WHITE, false)
	check(donut_shown and not fc2.donut.visible, "personnages : donut de progression piloté par set_donut")
	fc2.set_light_tint(Color(0.55, 0.62, 0.75))
	check(fc2.get_light_tint().is_equal_approx(Color(0.55, 0.62, 0.75)), "personnages : teinte d'ambiance mémorisée (get_light_tint)")
	fc2.free()
	# Mobilier : aucun chevauchement au sol avec tous les modules et établis.
	var gf := TycoonGame.new()
	gf.setup(883)
	gf.start_fresh(false)
	for room in gf.c.rooms:
		gf.unlocked_rooms[str(room.id)] = true
	for rid in gf.c.room_items.keys():
		for item in gf.c.room_items[rid]:
			if not gf.room_items.has(rid):
				gf.room_items[rid] = {}
			gf.room_items[rid][str(item.id)] = 1
	for slot in gf.c.bench_slots:
		gf.bench_levels[str(slot.id)] = 0
	var fw := ShopWorld.new()
	fw.name = "P1FurnitureWorld"
	root.add_child(fw)
	fw.setup(gf)
	await process_frame
	await process_frame
	var overlap_list: Array = []
	var bounds_ok := true
	var boxes_total := 0
	for rid in ["main_workshop", "reception", "storage", "laboratory", "office", "premium_lab", "showroom", "break_room"]:
		var room_def := gf.room_def(rid)
		var rpos: Vector2 = room_def.pos
		var candidates: Array = []
		if rid == "reception":
			# Accueil de base : coque map_shop et modules achetés dans main_props_root.
			for ch in fw.get_children():
				if ch is Node3D and ch.is_in_group(GridManager.GRID_OBSTACLE_GROUP):
					candidates.append(ch)
			if fw.main_props_root != null:
				for ch in fw.main_props_root.get_children():
					if ch is Node3D:
						candidates.append(ch)
		else:
			var room_node: Node3D = fw.room_nodes.get(rid)
			if room_node != null:
				for ch in room_node.get_children():
					if ch is Node3D and ch.is_in_group(GridManager.GRID_OBSTACLE_GROUP):
						candidates.append(ch)
		var boxes: Array = []
		for ch in candidates:
			var bb := fw._grid_group_world_aabb(ch)
			if bb.size.x < 0.05 or bb.size.z < 0.05 or bb.size.y < 0.08:
				continue
			if bb.position.y > 0.75:
				continue
			boxes.append({"name": str(ch.name), "box": bb})
		for bid in gf.bench_levels.keys():
			var bench_sid := str(bid)
			if gf.slot_room_id(bench_sid) != rid:
				continue
			var spos: Vector2 = gf.slot_world_pos(bench_sid)
			var bench_y: float = gf.slot_floor_y(bench_sid)
			boxes.append({"name": bench_sid, "box": AABB(Vector3(spos.x - 1.0, bench_y, spos.y - 0.55), Vector3(2.0, 1.1, 1.1))})
		boxes_total += boxes.size()
		for i in boxes.size():
			var ba: AABB = (boxes[i] as Dictionary).box
			if ba.position.x < rpos.x - 6.95 - 0.01 or ba.end.x > rpos.x + 6.95 + 0.01 or ba.position.z < rpos.y - 3.95 - 0.01 or ba.end.z > rpos.y + 3.95 + 0.01:
				bounds_ok = false
			for j in range(i + 1, boxes.size()):
				var bd: Dictionary = boxes[j]
				var bb2: AABB = bd.box
				var ix := minf(ba.end.x, bb2.end.x) - maxf(ba.position.x, bb2.position.x)
				var iz := minf(ba.end.z, bb2.end.z) - maxf(ba.position.z, bb2.position.z)
				var iy := minf(ba.end.y, bb2.end.y) - maxf(ba.position.y, bb2.position.y)
				if ix > 0.03 and iz > 0.03 and iy > 0.08:
					overlap_list.append("%s:%s × %s" % [rid, str((boxes[i] as Dictionary).name), str(bd.name)])
	check(overlap_list.is_empty() and boxes_total >= 25, "mobilier : aucun chevauchement au sol dans les 8 pièces (Accueil de base, Atelier et annexes ; %d objets vérifiés) %s" % [boxes_total, str(overlap_list).left(160)])
	check(bounds_ok, "mobilier : tous les meubles restent dans l'emprise de leur pièce")
	fw.free()
	gf.free()
	world.free()
	gw.free()
	_clean_saves()

func _test_annex_circulation() -> void:
	print("[4a] Circulation dans les salles annexes : murs, mobilier et passages")
	_clean_saves()
	# Réserve verrouillée : le passage logique reste fermé et les murs bloquent.
	var gl := TycoonGame.new()
	gl.name = "AnnexLockedGame"
	root.add_child(gl)
	gl.setup(884)
	gl.start_fresh(false)
	var wl := ShopWorld.new()
	wl.name = "AnnexLockedWorld"
	root.add_child(wl)
	wl.setup(gl)
	await process_frame
	await process_frame
	check(wl._actor_blocked(Vector3(0.0, 0.0, 4.0)) and wl._actor_blocked(Vector3(2.0, 0.0, 12.0)), "annexes verrouillées : murs et passage fermé bloquent les personnages")
	check(wl._nav_ready and wl._nav_find_path(GameContent.WORKER_IDLE_POINT, Vector3(0.0, 0.0, 10.0)).is_empty(), "annexes verrouillées : la navigation ne trouve aucun chemin vers la Réserve")
	# Reconstruction dynamique : débloquer la Réserve ouvre le passage et la grille A*.
	var nav_generation_before: int = wl._nav_generation
	gl.unlocked_rooms["storage"] = true
	gl.room_updated.emit("storage")
	await process_frame
	wl._refresh_actor_obstacles()
	var unlocked_nav := wl._nav_find_path(GameContent.WORKER_IDLE_POINT, Vector3(0.0, 0.0, 10.0))
	check(wl._nav_generation > nav_generation_before and not wl._actor_blocked(Vector3(0.0, 0.0, 4.0)) and not unlocked_nav.is_empty() and not wl._nav_point_blocked(unlocked_nav[unlocked_nav.size() - 1]), "navigation : débloquer une pièce reconstruit la grille et ouvre le passage")
	var wl_passages := wl.rooms_root.get_node_or_null("RoomPassages")
	var wl_portal := wl_passages.get_node_or_null("RoomPassage_reception_storage") as Node3D if wl_passages != null else null
	var wl_glow := wl.rooms_root.get_node_or_null("RoomGlow")
	check(wl_portal != null and wl_portal.get_node_or_null("PassageLight") is OmniLight3D and wl_passages.get_node_or_null("RoomPassage_reception_main_workshop") == null, "ouvertures : portique Accueil↔Réserve visible avec lumière de seuil, aucun portique vers l'Atelier verrouillé")
	check(wl_glow != null and wl_glow.get_node_or_null("RoomContour_reception") != null and wl_glow.get_node_or_null("RoomContour_storage") != null and wl_glow.get_node_or_null("RoomContour_main_workshop") == null, "contours lumineux : Accueil et Réserve ouverts, Atelier verrouillé sans contour")
	if not gl.room_items.has("storage"):
		gl.room_items["storage"] = {}
	gl.room_items["storage"]["storage_shelves"] = true
	wl._refresh_actor_obstacles()
	var wl_shelf_def: Dictionary = gl.room_item_def("storage", "storage_shelves")
	var wl_storage_pos: Vector2 = gl.room_def("storage").pos
	var wl_shelf_local: Vector2 = wl_shelf_def.get("local", Vector2.ZERO)
	var wl_shelf_world := Vector2(wl_storage_pos.x + wl_shelf_local.x, wl_storage_pos.y + wl_shelf_local.y)
	check(not wl_shelf_def.is_empty() and wl._actor_blocked(Vector3(wl_shelf_world.x, 0.0, wl_shelf_world.y)), "navigation : un meuble acheté après coup entre dans les obstacles et la grille")
	wl.free()
	gl.free()
	await process_frame
	# Partie complète : toutes les pièces, tous les modules et les 12 établis.
	var gc := _make_long_run_game(884, 0, 0, true)
	for slot in gc.c.bench_slots:
		if not gc.bench_levels.has(str(slot.id)):
			gc.bench_levels[str(slot.id)] = 0
	# Mobilier de l'Atelier principal acheté lui aussi : collisions et navigation complètes.
	for i in 20:
		TestHelpers.add_full_money(gc)
		if not gc.can_purchase_room_item("main_workshop"):
			break
		gc.purchase_room_item("main_workshop")
	var wc := ShopWorld.new()
	wc.name = "AnnexCirculationWorld"
	root.add_child(wc)
	wc.setup(gc)
	await process_frame
	await process_frame
	var blocked_ok := true
	var obstacle_checks: Array = [
		[Vector3(2.0, 0.0, 12.0), "mur Réserve / Salle d'exposition hors ouverture"],
		[Vector3(12.0, 0.0, 12.0), "mur Laboratoire / Salle premium hors ouverture"],
		[Vector3(0.0, 0.0, -2.5), "comptoir de l'Accueil"],
	]
	for raw_item_obs in [["storage", "storage_shelves", "étagères de la Réserve"], ["laboratory", "lab_cleanroom", "table de la zone propre du Laboratoire"], ["premium_lab", "premium_bench", "établi premium de la Salle premium"], ["main_workshop", "tool_cabinet", "armoire à outils de l'Atelier"]]:
		var item_rid := str(raw_item_obs[0])
		var item_def: Dictionary = gc.room_item_def(item_rid, str(raw_item_obs[1]))
		if item_def.is_empty():
			blocked_ok = false
			continue
		var room_p: Vector2 = gc.room_def(item_rid).pos
		var item_local: Vector2 = item_def.local
		obstacle_checks.append([Vector3(room_p.x + item_local.x, 0.0, room_p.y + item_local.y), str(raw_item_obs[2])])
	var fixed_storage: Array = wc.ACTOR_ROOM_FIXED_OBSTACLES.get("storage", [])
	if not fixed_storage.is_empty():
		var fs: Array = fixed_storage[0]
		var storage_p: Vector2 = gc.room_def("storage").pos
		obstacle_checks.append([Vector3(storage_p.x + float(fs[0]), 0.0, storage_p.y + float(fs[1])), "rayonnage fixe de la Réserve"])
	for bench_check_sid in ["bench_1", "bench_7", "bench_11"]:
		var bench_check_pos: Vector2 = gc.slot_world_pos(str(bench_check_sid))
		obstacle_checks.append([Vector3(bench_check_pos.x, 0.0, bench_check_pos.y), "établi %s" % str(bench_check_sid)])
	for raw_obs in obstacle_checks:
		var obs: Array = raw_obs
		if not wc._actor_blocked(obs[0] as Vector3):
			blocked_ok = false
			print("  obstacle non bloquant : %s" % str(obs[1]))
	check(blocked_ok, "annexes : murs, comptoir et mobilier (fixe, acheté, étais) bloquent les personnages")
	var passages_ok := true
	var portals_ok := true
	var wc_passages_root := wc.rooms_root.get_node_or_null("RoomPassages")
	for raw_passage in wc.ACTOR_PASSAGES:
		var passage: Dictionary = raw_passage
		var passage_mid: Vector2 = passage.point
		if wc._actor_blocked(Vector3(passage_mid.x, 0.0, passage_mid.y)):
			passages_ok = false
			print("  passage bloqué : %s" % str(passage_mid))
		var portal_name := "RoomPassage_%s_%s" % [str(passage.a), str(passage.b)]
		var portal_node := wc_passages_root.get_node_or_null(portal_name) as Node3D if wc_passages_root != null else null
		if portal_node == null or portal_node.get_node_or_null("PassageLight") == null:
			portals_ok = false
			print("  portique absent ou sans lumière : %s" % portal_name)
	var wc_glow := wc.rooms_root.get_node_or_null("RoomGlow")
	check(wc.ACTOR_PASSAGES.size() == 10 and passages_ok and portals_ok and wc_glow != null and wc_glow.get_node_or_null("RoomContour_reception") != null and wc_glow.get_node_or_null("RoomContour_main_workshop") != null, "ouvertures : les 10 passages logiques sont franchissables avec portique, lumière de seuil et contours lumineux")
	# Un personnage ne traverse pas un mur sans ouverture (loin des milieux de passage).
	var walker := CharacterVisual.new("tech", 9, false)
	wc.characters_root.add_child(walker)
	walker.global_position = Vector3(-1.5, 0.0, 10.2)
	var wall_blocked := not wc._nav_line_clear(Vector2(-1.5, 11.5), Vector2(-1.5, 12.5))
	var crossed_wall_storage := false
	for step in 150:
		wc._move_character(walker, Vector3(-1.5, 0.0, 13.5), 1.0 / 30.0, 4.0)
		var p_now := walker.global_position
		if wc._actor_blocked(p_now):
			wall_blocked = false
		# Mur Réserve / Salle d'exposition (z 11,8..12,2) : seul le passage central |x| < 0,9 est ouvert.
		if p_now.z > 11.74 and p_now.z < 12.26 and absf(p_now.x) > 0.92:
			crossed_wall_storage = true
	wall_blocked = wall_blocked and not crossed_wall_storage and walker.global_position.z > 12.3 and absf(walker.global_position.x) < 3.0
	walker.global_position = Vector3(10.0, 0.0, 13.2)
	walker.remove_meta("actor_route_target")
	walker.remove_meta("actor_slide")
	walker.remove_meta("actor_nav_path")
	var crossed_wall_premium := false
	for step in 150:
		wc._move_character(walker, Vector3(0.0, 0.0, 16.0), 1.0 / 30.0, 4.0)
		var p_prem := walker.global_position
		if wc._actor_blocked(p_prem):
			wall_blocked = false
		# Mur Salle d'exposition / Salle premium (x 6,8..7,2) : seul le passage central |z - 16| < 0,9 est ouvert.
		if p_prem.x > 6.74 and p_prem.x < 7.26 and absf(p_prem.z - 16.0) > 0.92:
			crossed_wall_premium = true
	wall_blocked = wall_blocked and not crossed_wall_premium and walker.global_position.x < 6.7 and absf(walker.global_position.z - 16.0) < 3.0
	check(wall_blocked, "annexes : un personnage ne traverse pas un mur hors passage (s'arrête sur la face interne visible)")
	# Grand pas (vitesse ×8, image lente) : les sous-étapes empêchent de sauter le mur.
	walker.global_position = Vector3(-1.5, 0.0, 10.8)
	walker.remove_meta("actor_route_target")
	walker.remove_meta("actor_slide")
	walker.remove_meta("actor_nav_path")
	var fast_ok := true
	for step in 12:
		wc._move_character(walker, Vector3(-1.5, 0.0, 13.5), 0.3, 4.0)
		var p_fast := walker.global_position
		if wc._actor_blocked(p_fast):
			fast_ok = false
		if p_fast.z > 11.74 and p_fast.z < 12.26 and absf(p_fast.x) > 0.92:
			fast_ok = false
	fast_ok = fast_ok and walker.global_position.z > 12.3 and absf(walker.global_position.x) < 3.0
	check(fast_ok, "annexes : pas de traversée de mur à grand pas (vitesse ×8, image lente)")
	# Mobilier acheté : le personnage contourne les étagères sans les traverser.
	var shelves_def: Dictionary = gc.room_item_def("storage", "storage_shelves")
	var shelves_room_pos: Vector2 = gc.room_def("storage").pos
	var shelves_local: Vector2 = shelves_def.get("local", Vector2(0.8, -1.6))
	var shelves_world := Vector2(shelves_room_pos.x + shelves_local.x, shelves_room_pos.y + shelves_local.y)
	var shelf_start := Vector3(shelves_world.x, 0.0, shelves_world.y - 1.2)
	var shelf_goal := Vector3(shelves_world.x, 0.0, shelves_world.y + 1.2)
	walker.global_position = shelf_start
	walker.remove_meta("actor_route_target")
	walker.remove_meta("actor_slide")
	var furniture_ok := true
	var furniture_arrived := false
	for step in 400:
		furniture_arrived = wc._move_character(walker, shelf_goal, 1.0 / 30.0, 4.0)
		if wc._actor_blocked(walker.global_position):
			furniture_ok = false
			break
		if furniture_arrived:
			break
	var shelf_remain := Vector2(walker.global_position.x - shelf_goal.x, walker.global_position.z - shelf_goal.z).length()
	check(furniture_ok and furniture_arrived and shelf_remain < 0.09, "annexes : un personnage contourne le mobilier acheté sans le traverser")
	# Grille de navigation : itinéraire libre vers chacun des 12 établis depuis l'Atelier.
	var nav_paths_ok := true
	var nav_paths_count := 0
	for slot in gc.c.bench_slots:
		var nav_sid := str(slot.id)
		if not gc.bench_levels.has(nav_sid):
			continue
		var nav_pos: Vector2 = gc.slot_world_pos(nav_sid)
		var nav_target: Vector3 = GameContent.bench_work_point(nav_pos)
		nav_target.y = gc.slot_floor_y(nav_sid)
		var nav_path := wc._nav_find_path(GameContent.WORKER_IDLE_POINT, nav_target)
		if nav_path.is_empty():
			nav_paths_ok = false
			print("  aucun chemin vers %s" % nav_sid)
			continue
		for nav_point in nav_path:
			if wc._nav_point_blocked(nav_point):
				nav_paths_ok = false
				print("  point de chemin bloqué vers %s : %s" % [nav_sid, str(nav_point)])
				break
		for seg_i in range(1, nav_path.size()):
			var seg_a := nav_path[seg_i - 1]
			var seg_b := nav_path[seg_i]
			var seg_steps := maxi(1, int(ceil(seg_a.distance_to(seg_b) / 0.125)))
			for s in range(1, seg_steps):
				if wc._nav_point_blocked(seg_a.lerp(seg_b, float(s) / float(seg_steps))):
					nav_paths_ok = false
					print("  segment de chemin bloqué vers %s" % nav_sid)
					break
		if nav_path[nav_path.size() - 1].distance_to(Vector2(nav_target.x, nav_target.z)) > 0.01:
			nav_paths_ok = false
			print("  chemin vers %s ne vise pas la cible : %s" % [nav_sid, str(nav_path[nav_path.size() - 1])])
		nav_paths_count += 1
	check(wc._nav_ready and nav_paths_count >= 12 and nav_paths_ok, "navigation : un itinéraire A* libre existe vers les 12 établis (%d chemins)" % nav_paths_count)
	# Circulation complète : Accueil → établi de chaque annexe via les ouvertures logiques, sans obstacle.
	var annex_rooms := {"bench_4": "storage", "bench_5": "storage", "bench_6": "storage", "bench_7": "laboratory", "bench_8": "laboratory", "bench_9": "laboratory", "bench_10": "laboratory", "bench_11": "premium_lab", "bench_12": "premium_lab"}
	var passage_adjacency: Dictionary = {}
	for raw_edge in wc.ACTOR_PASSAGES:
		var edge: Dictionary = raw_edge
		var ea := str(edge.a)
		var eb := str(edge.b)
		if not passage_adjacency.has(ea):
			passage_adjacency[ea] = []
		if not passage_adjacency.has(eb):
			passage_adjacency[eb] = []
		(passage_adjacency[ea] as Array).append(eb)
		(passage_adjacency[eb] as Array).append(ea)
	var circulation_ok := true
	var visited_ok := true
	for raw_bid in annex_rooms.keys():
		var bid := str(raw_bid)
		var target_pos: Vector2 = gc.slot_world_pos(bid)
		var target := GameContent.bench_work_point(target_pos)
		target.y = gc.slot_floor_y(bid)
		walker.global_position = GameContent.WORKER_IDLE_POINT
		walker.remove_meta("actor_route_target")
		walker.remove_meta("actor_slide")
		var rooms_seen: Array = []
		var arrived := false
		for step in 1800:
			arrived = wc._move_character(walker, target, 1.0 / 30.0, 4.0)
			if wc._actor_blocked(walker.global_position):
				circulation_ok = false
				print("  bloqué vers %s : %s" % [bid, str(walker.global_position)])
				break
			var rid_now := wc._room_id_at(walker.global_position.x, walker.global_position.z)
			if rid_now != "" and (rooms_seen.is_empty() or str(rooms_seen[-1]) != rid_now):
				rooms_seen.append(rid_now)
			if arrived:
				break
		var remain := Vector2(walker.global_position.x - target.x, walker.global_position.z - target.z).length()
		if not arrived or remain > 0.09:
			circulation_ok = false
			print("  %s non atteint : reste %.2f m" % [bid, remain])
		var route_ok: bool = rooms_seen.size() >= 2 and str(rooms_seen[0]) == "reception" and str(rooms_seen[rooms_seen.size() - 1]) == gc.slot_room_id(bid)
		for ri in range(1, rooms_seen.size()):
			var prev_room := str(rooms_seen[ri - 1])
			var next_room := str(rooms_seen[ri])
			if not (passage_adjacency.get(prev_room, []) as Array).has(next_room):
				route_ok = false
		if not route_ok:
			visited_ok = false
			print("  trajet %s inattendu : %s" % [bid, str(rooms_seen)])
	check(circulation_ok, "circulation : les 9 établis des annexes sont atteints sans traverser mur ni mobilier")
	check(visited_ok, "circulation : chaque trajet relie l'Accueil à l'annexe par les 10 ouvertures logiques")
	# Retour d'un établi de chaque annexe vers le comptoir de l'Accueil.
	var return_ok := true
	for raw_bid in ["bench_6", "bench_10", "bench_12"]:
		var bid := str(raw_bid)
		var back_pos: Vector2 = gc.slot_world_pos(bid)
		var back_target := GameContent.bench_work_point(back_pos)
		back_target.y = gc.slot_floor_y(bid)
		walker.global_position = back_target
		walker.remove_meta("actor_route_target")
		walker.remove_meta("actor_slide")
		var counter_target := GameContent.tech_counter_point(0)
		var arrived := false
		for step in 1800:
			arrived = wc._move_character(walker, counter_target, 1.0 / 30.0, 4.0)
			if wc._actor_blocked(walker.global_position):
				return_ok = false
				print("  retour bloqué depuis %s : %s" % [bid, str(walker.global_position)])
				break
			if arrived:
				break
		var remain_back := Vector2(walker.global_position.x - counter_target.x, walker.global_position.z - counter_target.z).length()
		if not arrived or remain_back > 0.09:
			return_ok = false
			print("  retour %s non atteint : reste %.2f m" % [bid, remain_back])
	check(return_ok, "circulation : retour des établis des annexes vers le comptoir de l'Accueil")
	# Trajets entre établis d'une même annexe : contournement du mobilier dense.
	var same_room_ok := true
	var same_room_legs := [["bench_4", "bench_6"], ["bench_7", "bench_10"], ["bench_11", "bench_12"]]
	for raw_leg in same_room_legs:
		var leg: Array = raw_leg
		var from_sid := str(leg[0])
		var to_sid := str(leg[1])
		var leg_from: Vector3 = GameContent.bench_work_point(gc.slot_world_pos(from_sid))
		var leg_to: Vector3 = GameContent.bench_work_point(gc.slot_world_pos(to_sid))
		leg_from.y = gc.slot_floor_y(from_sid)
		leg_to.y = gc.slot_floor_y(to_sid)
		walker.global_position = leg_from
		walker.remove_meta("actor_route_target")
		walker.remove_meta("actor_slide")
		var leg_arrived := false
		for step in 900:
			leg_arrived = wc._move_character(walker, leg_to, 1.0 / 30.0, 4.0)
			if wc._actor_blocked(walker.global_position):
				same_room_ok = false
				print("  trajet %s→%s bloqué : %s" % [str(leg[0]), str(leg[1]), str(walker.global_position)])
				break
			if leg_arrived:
				break
		var leg_remain := Vector2(walker.global_position.x - leg_to.x, walker.global_position.z - leg_to.z).length()
		if not leg_arrived or leg_remain > 0.09:
			same_room_ok = false
			print("  trajet %s→%s non atteint : reste %.2f m" % [str(leg[0]), str(leg[1]), leg_remain])
	check(same_room_ok, "navigation : trajets entre établis d'une même annexe autour du mobilier dense")
	# Grand pas : traversée complète jusqu'à l'établi 12 (vitesse ×8, image lente).
	var nav_fast_target: Vector3 = GameContent.bench_work_point(gc.slot_world_pos("bench_12"))
	nav_fast_target.y = gc.slot_floor_y("bench_12")
	walker.global_position = GameContent.WORKER_IDLE_POINT
	walker.remove_meta("actor_route_target")
	walker.remove_meta("actor_slide")
	var nav_fast_ok := true
	var nav_fast_arrived := false
	for step in 400:
		nav_fast_arrived = wc._move_character(walker, nav_fast_target, 0.3, 4.0)
		if wc._actor_blocked(walker.global_position):
			nav_fast_ok = false
			print("  grand pas bloqué : %s" % str(walker.global_position))
			break
		if nav_fast_arrived:
			break
	var nav_fast_remain := Vector2(walker.global_position.x - nav_fast_target.x, walker.global_position.z - nav_fast_target.z).length()
	check(nav_fast_ok and nav_fast_arrived and nav_fast_remain <= 0.09, "navigation : grand pas (vitesse ×8, image lente) jusqu'à l'établi 12 sans traverser mur ni mobilier")
	wc.free()
	gc.free()
	await process_frame
	_clean_saves()

func _make_long_run_game(seed_value: int, techs: int, cashiers: int, maxed: bool = true) -> TycoonGame:
	## Boutique complète (ou partie neuve si maxed=false) pour le test longue durée.
	var game := TycoonGame.new()
	root.add_child(game)
	game.setup(seed_value)
	game.start_fresh(false)
	game.rng.seed = seed_value
	if not maxed:
		return game
	TestHelpers.add_full_money(game)
	TestHelpers.add_full_reputation(game)
	game.xp = TycoonGame.XP_FOR_MAX_LEVEL
	game.level = game.level_from_xp(game.xp)
	for i in 4:
		game.upgrade_shop()
	game.upgrade_cash_desk()
	for t in game.c.trainings:
		game.complete_training(str(t.id))
	for tool in game.c.tools:
		game.purchase_tool(str(tool.id))
	for pass_i in 12:
		TestHelpers.add_full_money(game)
		TestHelpers.add_full_reputation(game)
		for room in game.c.rooms:
			var rid := str(room.id)
			if not game.unlocked_rooms.has(rid):
				game.unlock_room(rid)
			if game.unlocked_rooms.has(rid):
				while game.can_purchase_room_item(rid):
					game.purchase_room_item(rid)
	while game.bench_levels.size() < techs and not game.next_free_bench_slot().is_empty():
		if not game.purchase_workbench():
			break
	for i in techs:
		game.hire_technician("tech_apprentice")
	for i in cashiers:
		game.hire_cashier("cashier_host")
	TestHelpers.add_full_money(game)
	return game

func _simulate_full_world(seed_value: int, techs: int, cashiers: int, minutes: float, maxed: bool = true) -> Dictionary:
	## Fait tourner une partie complète avec le monde 3D headless et mesure les blocages.
	var game := _make_long_run_game(seed_value, techs, cashiers, maxed)
	var lost := [0]
	game.customer_removed.connect(func(_c, reason):
		if str(reason) == "lost":
			lost[0] += 1)
	var world := ShopWorld.new()
	root.add_child(world)
	world.setup(game)
	game.world_attached = true
	world.game_speed = 1.0
	var dt := 0.1
	var total := minutes * 60.0
	var steps := int(round(total / dt))
	var served_by_min: Array = []
	var last_served := 0
	var max_leaving_timer := 0.0
	var max_blocked_streak := 0
	var blocked_streak: Dictionary = {}
	var max_unentered := 0.0
	var unentered_since := -1.0
	var max_gap := 0.0
	var since_served := 0.0
	var max_checkout_wait := 0.0
	var checkout_since: Dictionary = {}
	var max_intake_wait := 0.0
	var intake_since: Dictionary = {}
	var storage_ids: Dictionary = {}
	var storage_counter_seen := false
	var shared_slots := 0
	var shared_points := 0
	for emp in game.tech_employees():
		var bid := str(emp.get("assigned_bench", ""))
		if bid != "" and str(game.slot_def(bid).get("gating_room", "")) == "storage":
			storage_ids[str(emp.id)] = true
	for step in steps:
		var t := step * dt
		game.tick(dt)
		world._process(dt)
		if game.clients_served > last_served:
			if t > 5.0:
				max_gap = maxf(max_gap, since_served)
			since_served = 0.0
			last_served = game.clients_served
		else:
			since_served += dt
		for entry in world.leaving_customers:
			max_leaving_timer = maxf(max_leaving_timer, float(entry.get("timer", 0.0)))
		world._collect_frame_actors()
		for raw_nd in world._frame_actors:
			var nd: CharacterVisual = raw_nd as CharacterVisual
			var nid: int = nd.get_instance_id()
			if world._actor_blocked(nd.global_position):
				blocked_streak[nid] = int(blocked_streak.get(nid, 0)) + 1
				max_blocked_streak = maxi(max_blocked_streak, int(blocked_streak[nid]))
			else:
				blocked_streak.erase(nid)
		var unentered := 0
		for cid in world.customer_vis.keys():
			var e = world.customer_vis[cid]
			if e != null and is_instance_valid(e.node) and not bool(e.get("entered", false)):
				unentered += 1
		if unentered > 0:
			if unentered_since < 0.0:
				unentered_since = t
			max_unentered = maxf(max_unentered, t - unentered_since)
		else:
			unentered_since = -1.0
		var ids_now: Dictionary = {}
		for cust in game.customers:
			var cid := str(cust.id)
			ids_now[cid] = true
			if bool(cust.get("checkout_pending", false)):
				if not checkout_since.has(cid):
					checkout_since[cid] = t
				max_checkout_wait = maxf(max_checkout_wait, t - float(checkout_since[cid]))
			else:
				checkout_since.erase(cid)
			if bool(cust.get("is_in_intake", false)) or game._has_intake_for(cid):
				if not intake_since.has(cid):
					intake_since[cid] = t
				max_intake_wait = maxf(max_intake_wait, t - float(intake_since[cid]))
			else:
				intake_since.erase(cid)
		for cid in checkout_since.keys():
			if not ids_now.has(cid):
				checkout_since.erase(cid)
		for cid in intake_since.keys():
			if not ids_now.has(cid):
				intake_since.erase(cid)
		var seen_slots: Dictionary = {}
		var seen_points: Dictionary = {}
		for raw_tasks in [game.intakes, game.checkouts]:
			for task in raw_tasks:
				var slot := int(task.get("slot", -1))
				if slot < 0 or slot > 3 or seen_slots.has(slot):
					shared_slots += 1
				seen_slots[slot] = true
				var pt := game._customer_counter_point(str(task.get("customer_id", "")))
				var pk := "%.2f:%.2f" % [pt.x, pt.z]
				if seen_points.has(pk):
					shared_points += 1
				seen_points[pk] = true
		for eid in game.worker_at_counter.keys():
			if storage_ids.has(eid):
				storage_counter_seen = true
		if (step + 1) % int(60.0 / dt) == 0:
			served_by_min.append(game.clients_served)
	var result := {
		"served": game.clients_served, "lost": lost[0], "served_by_min": served_by_min,
		"max_gap": max_gap, "max_unentered": max_unentered, "max_leaving_timer": max_leaving_timer,
		"max_blocked_streak": max_blocked_streak * dt, "max_intake_wait": max_intake_wait,
		"max_checkout_wait": max_checkout_wait, "storage_counter_seen": storage_counter_seen,
		"shared_slots": shared_slots, "shared_points": shared_points,
		"employees_tech": game.hired_tech_count(), "employees_cashier": game.hired_cashier_count(),
		"benches": game.bench_levels.size(),
	}
	world.free()
	game.free()
	return result

func _test_world_long_run() -> void:
	print("[4b] Parties complètes avec monde 3D (début 8 min, 10 min et 30 min simulées)")
	_clean_saves()
	var scenarios := [
		{"seed": 1002, "techs": 0, "cashiers": 0, "minutes": 8.0, "maxed": false, "storage": false, "min_served": 12, "gap": 75.0, "wait": 75.0, "every_min": false, "allow_lost": false},
		{"seed": 1001, "techs": 5, "cashiers": 0, "minutes": 10.0, "maxed": true, "storage": true, "min_served": 60, "gap": 60.0, "wait": 40.0, "every_min": true, "allow_lost": false},
		{"seed": 1003, "techs": 12, "cashiers": 2, "minutes": 30.0, "maxed": true, "storage": false, "min_served": 150, "gap": 60.0, "wait": 40.0, "every_min": true, "allow_lost": false},
	]
	for sc in scenarios:
		var minutes := float(sc.minutes)
		var r := _simulate_full_world(int(sc.seed), int(sc.techs), int(sc.cashiers), minutes, bool(sc.maxed))
		var label := "%d techs, %d caissier(s), %d min" % [int(sc.techs), int(sc.cashiers), int(minutes)]
		var by_min: Array = r.served_by_min
		var progressed := by_min.size() == int(minutes) and int(by_min[-1]) >= int(sc.min_served)
		if bool(sc.every_min):
			for i in range(1, by_min.size()):
				if int(by_min[i]) <= int(by_min[i - 1]):
					progressed = false
		check(progressed and int(r.employees_tech) == int(sc.techs) and int(r.employees_cashier) == int(sc.cashiers) and int(r.benches) >= int(sc.techs), "longue durée (%s) : service en progrès (%s)" % [label, str(by_min)])
		var lost_ok := bool(sc.allow_lost) or int(r.lost) == 0
		check(int(r.served) >= int(sc.min_served) and lost_ok, "longue durée (%s) : %d servis, %d perdu(s)" % [label, int(r.served), int(r.lost)])
		check(float(r.max_gap) <= float(sc.gap) and float(r.max_unentered) <= 10.0 and float(r.max_leaving_timer) <= 10.0, "longue durée (%s) : pas de gel (attente max %.1f s, entrée max %.1f s, sortie max %.1f s)" % [label, float(r.max_gap), float(r.max_unentered), float(r.max_leaving_timer)])
		check(float(r.max_blocked_streak) <= 3.0 and float(r.max_intake_wait) <= float(sc.wait) and float(r.max_checkout_wait) <= float(sc.wait), "longue durée (%s) : acteurs débloqués ( %.1f s dans un mur, accueil %.1f s, caisse %.1f s)" % [label, float(r.max_blocked_streak), float(r.max_intake_wait), float(r.max_checkout_wait)])
		check(int(r.shared_slots) == 0 and int(r.shared_points) == 0, "longue durée (%s) : aucun poste ni point de comptoir partagé avant/après accueil et encaissement (%d / %d)" % [label, int(r.shared_slots), int(r.shared_points)])
		if bool(sc.storage):
			check(bool(r.storage_counter_seen), "longue durée (%s) : un technicien de la Réserve passe au comptoir" % label)
	_clean_saves()

func _room_mesh_aabb(room_root: Node3D) -> AABB:
	var out := AABB()
	var has := false
	var stack: Array = []
	for ch in room_root.get_children():
		stack.append(ch)
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mi := node as MeshInstance3D
			var xf := Transform3D.IDENTITY
			var cur: Node = mi
			while cur != room_root and cur != null:
				if cur is Node3D:
					xf = (cur as Node3D).transform * xf
				cur = cur.get_parent()
			var box: AABB = xf * mi.get_aabb()
			if has:
				out = out.merge(box)
			else:
				out = box
				has = true
		for c in node.get_children():
			stack.append(c)
	return out

func _gear_has_expected_pieces(group: Node3D, names: Array, group_visible: bool) -> bool:
	## Vérifie qu'un groupe d'équipement d'établi contient exactement les pièces nommées,
	## toutes activées, et que le groupe est visible ou masqué selon le palier courant.
	if group == null or group.visible != group_visible or group.get_child_count() != names.size():
		return false
	for raw_name in names:
		var node := group.get_node_or_null(str(raw_name)) as Node3D
		if node == null or not node.visible:
			return false
	return true

func _test_upgrade_visuals() -> void:
	print("[4b] Visuels liés aux paliers (caisse, enseigne, établis, modules, reset)")
	_clean_saves()
	var g := TycoonGame.new()
	g.name = "VisualGame"
	root.add_child(g)
	g.setup(778)
	g.start_fresh(false)
	var world := ShopWorld.new()
	world.name = "VisualWorld"
	root.add_child(world)
	world.setup(g)
	await process_frame
	TestHelpers.add_full_money(g)
	TestHelpers.add_full_reputation(g)
	g.xp = TycoonGame.XP_FOR_MAX_LEVEL
	g.level = g.level_from_xp(g.xp)
	# Caisse : 2 niveaux visuels.
	check(world.get_node_or_null("CashDeskExtras") == null and g.cash_desk_level == 0, "caisse niveau 1 : aucun extra construit")
	var cash1_up := g.upgrade_cash_desk()
	await process_frame
	var cash1 := world.get_node_or_null("CashDeskExtras") as Node3D
	check(cash1_up and cash1 != null and world.get_child_count() >= 1 and not g.upgrade_cash_desk(), "caisse niveau 2 : extra visuel construit et niveau maximum refusé")
	# Enseigne : 1 à 4 étoiles selon le niveau de boutique (5 paliers).
	check(world.get_node_or_null("ShopLevelExtras") == null and g.shop_level_index == 0, "enseigne niveau 1 : aucun extra construit")
	var stars_ok := true
	for lvl in range(1, 5):
		if not g.upgrade_shop():
			stars_ok = false
			break
		await process_frame
		var ext := world.get_node_or_null("ShopLevelExtras") as Node3D
		if ext == null:
			stars_ok = false
			continue
		var star_xs := _sign_star_xs(ext)
		if star_xs.size() != lvl or _root_child_count(world, "ShopLevelExtras") != 1:
			stars_ok = false
			print("  enseigne niveau %d : étoiles=%d" % [lvl, star_xs.size()])
	check(stars_ok and g.shop_level_index == 4 and not g.upgrade_shop(), "enseigne : une étoile par palier de boutique (1 à 4), sans doublon")
	# Établis : 3 paliers réels ; chaque équipement est nommé et vérifié pièce par pièce.
	var pro_pieces := [
		"ProDrawer", "ProDrawerHandle", "ProScrewTray", "ProScrewTrayInset",
		"ProShelf", "ProPartsBinBlue", "ProPartsBinGold",
	]
	var expert_pieces := [
		"ExpertMagnifierPost", "ExpertMagnifierArm", "ExpertMagnifierRing", "ExpertMagnifierLens",
		"ExpertFumeExtractorPost", "ExpertFumeExtractorArm", "ExpertFumeExtractorHood", "ExpertFumeExtractorLight",
		"ExpertOscilloscope", "ExpertOscilloscopeScreen", "ExpertOscilloscopeTop",
		"ExpertOscilloscopeProbe", "ExpertOscilloscopeProbeLight",
	]
	check(
		GameContent.bench_tier_index(BenchVisual.PRO_TIER_ID) == 1
		and GameContent.bench_tier_index(BenchVisual.EXPERT_TIER_ID) == 2,
		"établi : paliers visuels Pro et Expert alignés sur content.gd"
	)
	var bv := world.bench_visuals.get("bench_1") as BenchVisual
	check(
		bv != null and int(bv.get("_tier_idx")) == 0 and bv.tier_extras.is_empty()
		and bv.get_node_or_null("ProGear") == null and bv.get_node_or_null("ExpertGear") == null,
		"établi palier Basique : aucun équipement de palier"
	)
	check(g.upgrade_workbench("bench_1"), "établi : passage au palier Pro")
	await process_frame
	bv = world.bench_visuals.get("bench_1") as BenchVisual
	var pro_gear := (bv.get_node_or_null("ProGear") as Node3D) if bv != null else null
	var expert_gear := (bv.get_node_or_null("ExpertGear") as Node3D) if bv != null else null
	var visible_pro := 0
	if bv != null:
		for entry in bv.tier_extras:
			var pair: Array = entry
			if is_instance_valid(pair[0]) and (pair[0] as Node3D).visible:
				visible_pro += 1
	check(
		bv != null and int(bv.get("_tier_idx")) == 1 and bv.tier_extras.size() == 2 and visible_pro == 1
		and _gear_has_expected_pieces(pro_gear, pro_pieces, true)
		and _gear_has_expected_pieces(expert_gear, expert_pieces, false),
		"établi palier Pro : tiroir, bac à vis, étagère et 2 bacs de pièces visibles ; Expert masqué"
	)
	# Le tiroir doit dépasser du panneau avant, et la poignée du tiroir (sinon il est caché).
	var drawer_visible_ok := false
	if pro_gear != null and bv != null:
		var drawer := pro_gear.get_node_or_null("ProDrawer") as MeshInstance3D
		var handle := pro_gear.get_node_or_null("ProDrawerHandle") as MeshInstance3D
		var front_panel := bv.get_node_or_null("FrontPanel") as MeshInstance3D
		if drawer != null and handle != null and front_panel != null and drawer.mesh is BoxMesh and handle.mesh is BoxMesh and front_panel.mesh is BoxMesh:
			var drawer_box := drawer.mesh as BoxMesh
			var handle_box := handle.mesh as BoxMesh
			var panel_box := front_panel.mesh as BoxMesh
			var drawer_front := drawer.position.z - drawer_box.size.z * 0.5
			var handle_front := handle.position.z - handle_box.size.z * 0.5
			var panel_front := front_panel.position.z - panel_box.size.z * 0.5
			drawer_visible_ok = drawer_front < panel_front - 0.01 and handle_front < drawer_front
	check(drawer_visible_ok, "établi palier Pro : façade du tiroir devant le panneau avant, poignée devant le tiroir")
	check(g.upgrade_workbench("bench_1") and g.upgrade_workbench("bench_1") == false, "établi : palier Expert atteint, palier suivant refusé")
	await process_frame
	bv = world.bench_visuals.get("bench_1") as BenchVisual
	pro_gear = (bv.get_node_or_null("ProGear") as Node3D) if bv != null else null
	expert_gear = (bv.get_node_or_null("ExpertGear") as Node3D) if bv != null else null
	var legacy_tiers_absent := bv != null
	if bv != null:
		for legacy_name in ["Tier1Gear", "Tier2Gear", "Tier3Gear", "Tier4Gear", "Tier5Gear"]:
			if bv.get_node_or_null(legacy_name) != null:
				legacy_tiers_absent = false
	check(
		bv != null and int(bv.get("_tier_idx")) == 2
		and _gear_has_expected_pieces(pro_gear, pro_pieces, true)
		and _gear_has_expected_pieces(expert_gear, expert_pieces, true)
		and legacy_tiers_absent,
		"établi palier Expert : Pro + loupe binoculaire, extraction de fumée et oscilloscope visibles ; aucun ancien palier visuel"
	)
	bv.set_state(true, false)
	var active_led := bv.led_mat.emission_enabled and bv.led_mat.emission_energy_multiplier > 0.0
	bv.set_state(false, false)
	check(active_led and is_zero_approx(bv.led_mat.emission_energy_multiplier) and bv.has_node("ExpertGear/ExpertOscilloscopeScreen/Trace"), "établi : le voyant s’allume et s’éteint, le signal est visible sur l’oscilloscope")
	# Modules de pièce : achat unique, sans socle d'amélioration ni texte 3D.
	check(g.unlocked_rooms.has("reception") and g.purchase_room_item("reception", "reception_counter") and g.purchase_room_item("reception", "reception_seats"), "modules d'Accueil achetés (pièce de base déjà déverrouillée)")
	await process_frame
	var rec_root := world.main_props_root
	var counter1 := rec_root.get_node_or_null("Item_reception_counter") as Node3D if rec_root != null else null
	var seats1 := rec_root.get_node_or_null("Item_reception_seats") as Node3D if rec_root != null else null
	check(counter1 != null and seats1 != null and _count_label3d(counter1) == 0 and _count_label3d(seats1) == 0, "modules : comptoir et zone d'attente construits dans l'Accueil de base sans texte 3D")
	check(counter1 != null and counter1.get_node_or_null("UpgradePlinth") == null and seats1 != null and seats1.get_node_or_null("UpgradePlinth") == null, "modules : aucun socle d'amélioration (achat unique)")
	# Reset : les extras de niveau sont reconstruits à neuf.
	g.start_fresh(false)
	await process_frame
	check(world.get_node_or_null("CashDeskExtras") == null and world.get_node_or_null("ShopLevelExtras") == null and g.shop_level_index == 0 and g.cash_desk_level == 0, "reset : extras de caisse et d'enseigne retirés")
	bv = world.bench_visuals.get("bench_1") as BenchVisual
	check(
		bv != null and int(bv.get("_tier_idx")) == 0 and bv.tier_extras.is_empty()
		and bv.get_node_or_null("ProGear") == null and bv.get_node_or_null("ExpertGear") == null
		and world.room_nodes.has("main_workshop") and not world.room_nodes.has("reception") and world.main_props_root != null and world.main_props_root.get_child_count() == 0,
		"reset : monde reconstruit (établi Basique sans équipement, Accueil de base et Atelier verrouillé aux mêmes identifiants)"
	)
	world.queue_free()
	g.queue_free()
	await process_frame
	_clean_saves()


func _test_module_preview() -> void:
	print("[4c] Aperçu d'un module : fantôme à la sélection, objet réel en dur à l'achat")
	_clean_saves()
	var g := TycoonGame.new()
	g.name = "PreviewGame"
	root.add_child(g)
	g.setup(779)
	g.start_fresh(false)
	TestHelpers.add_full_money(g)
	var world := ShopWorld.new()
	world.name = "PreviewWorld"
	root.add_child(world)
	world.setup(g)
	await process_frame
	world.focus_room("reception")
	var room_zoom := world.cam_zoom_target
	var room_target := world.cam_focus_target
	world.set_module_preview("reception", "reception_register")
	await process_frame
	var ghost := world.get_module_preview_ghost()
	var ghost_meshes: Array = ghost.find_children("*", "MeshInstance3D", true, false) if ghost != null else []
	var ghost_mat_ok := ghost != null and not ghost_meshes.is_empty()
	for raw_mesh in ghost_meshes:
		var mi := raw_mesh as MeshInstance3D
		var mat := mi.material_override as ShaderMaterial
		if mat == null or mat.shader == null or mat.shader.resource_path != "res://shaders/placement_ghost.gdshader":
			ghost_mat_ok = false
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			ghost_mat_ok = false
	var reg_local: Vector2 = g.room_item_def("reception", "reception_register").get("local", Vector2.ZERO)
	var reg_pos := Vector3(reg_local.x, 0.02, reg_local.y)
	check(ghost != null and ghost.name == "ModulePreview_reception_register" and ghost.get_parent() == world.module_preview_root and ghost.position.distance_to(reg_pos) < 0.001, "aperçu : fantôme du module sélectionné à son emplacement prévu, hors de la pièce")
	check(ghost_mat_ok, "aperçu : forme translucide (shader du fantôme), sans ombre portée")
	var blocked: bool = world._actor_blocked(Vector3(reg_pos.x, 0.0, reg_pos.z))
	var real_before := world.main_props_root.get_node_or_null("Item_reception_register")
	check(not blocked and real_before == null and not g.is_room_item_purchased("reception", "reception_register"), "aperçu : aucun objet réel ni obstacle avant l'achat, le fantôme ne bloque pas les personnages")
	check(is_equal_approx(world.cam_zoom_target, room_zoom) and world.cam_focus_target.distance_to(room_target) < 0.001, "aperçu : la caméra reste libre, aucun verrouillage sur le module")
	world._apply_camera_pan(Vector2(120.0, 60.0))
	world._apply_zoom_delta(0.25)
	var cam_free: bool = world.cam_focus_target.distance_to(room_target) > 0.01 and not is_equal_approx(world.cam_zoom_target, room_zoom)
	check(cam_free, "aperçu : glisser et molette déplacent toujours la caméra")
	world.focus_room("reception")
	world.set_module_preview("reception", "reception_decor")
	await process_frame
	var decor_ghost := world.get_module_preview_ghost()
	check(world.get_module_preview_item_id() == "reception_decor" and decor_ghost != null and decor_ghost.name == "ModulePreview_reception_decor" and world.module_preview_root.get_node_or_null("ModulePreview_reception_register") == null, "aperçu : changer de module remplace le fantôme")
	world.set_module_preview("reception", "reception_register")
	await process_frame
	var counter_bought := g.purchase_room_item("reception", "reception_counter")
	await process_frame
	var counter_real := world.main_props_root.get_node_or_null("Item_reception_counter") as Node3D
	var counter_meshes: Array = counter_real.find_children("*", "MeshInstance3D", true, false) if counter_real != null else []
	var counter_solid: bool = counter_real != null and counter_real.visible and not counter_meshes.is_empty()
	for raw_mesh in counter_meshes:
		var mi := raw_mesh as MeshInstance3D
		var mat := mi.material_override as ShaderMaterial
		if mat != null and mat.shader != null and mat.shader.resource_path == "res://shaders/placement_ghost.gdshader":
			counter_solid = false
	check(counter_bought and counter_solid and counter_real.scale.distance_to(Vector3.ONE) < 0.001, "achat : objet réel posé directement en dur, à sa taille d'origine")
	check(world.get_module_preview_item_id() == "reception_register" and world.get_module_preview_ghost() != null, "achat : le fantôme du module suivant reste affiché")
	world._on_room_updated("reception")
	await process_frame
	var rebuilt_ghost := world.get_module_preview_ghost()
	check(rebuilt_ghost != null and rebuilt_ghost.is_inside_tree() and rebuilt_ghost.name == "ModulePreview_reception_register", "reconstruction de la pièce : le fantôme d'aperçu est conservé")
	g.purchase_room_item("reception", "reception_register")
	await process_frame
	var reg_real := world.main_props_root.get_node_or_null("Item_reception_register") as Node3D
	check(world.get_module_preview_ghost() == null and world.get_module_preview_item_id() == "" and reg_real != null and reg_real.visible, "achat du module en aperçu : fantôme retiré, objet réel visible")
	world.set_module_preview("reception", "reception_register")
	await process_frame
	check(world.get_module_preview_ghost() == null, "aperçu : aucun fantôme pour un module déjà installé")
	world.set_module_preview("storage", "storage_shelves")
	await process_frame
	check(world.get_module_preview_ghost() == null, "aperçu : aucun fantôme dans une pièce verrouillée")
	world.set_module_preview("reception", "reception_decor")
	await process_frame
	world.clear_module_preview()
	await process_frame
	check(world.get_module_preview_ghost() == null and world.module_preview_root.get_child_count() == 0, "aperçu : effacer le fantôme retire le nœud")
	world.queue_free()
	g.queue_free()
	await process_frame
	_clean_saves()


func _test_module_preview_hud() -> void:
	print("[4d] Parcours joueur : fantôme à la sélection dans la fiche, objet en dur après CONSTRUIRE/CONFIRMER")
	_clean_saves()
	var g := TycoonGame.new()
	g.name = "PreviewHudGame"
	root.add_child(g)
	g.setup(780)
	g.start_fresh(false)
	TestHelpers.add_full_money(g)
	var world := ShopWorld.new()
	world.name = "PreviewHudWorld"
	root.add_child(world)
	world.setup(g)
	var hud := GameHUD.new()
	hud.name = "PreviewHudHUD"
	root.add_child(hud)
	hud.setup(g, world)
	await process_frame
	hud.open_room("reception")
	await process_frame
	var first_ghost := world.get_module_preview_ghost()
	check(hud.room_panel.visible and world.get_module_preview_item_id() == "reception_counter" and first_ghost != null and first_ghost.name == "ModulePreview_reception_counter", "HUD : ouverture de la fiche → fantôme du premier module non installé")
	hud._on_room_tab_selected("reception_register")
	await process_frame
	var reg_ghost := world.get_module_preview_ghost()
	check(world.get_module_preview_item_id() == "reception_register" and reg_ghost != null and reg_ghost.name == "ModulePreview_reception_register", "HUD : sélectionner une tuile → son fantôme s'affiche avant l'achat")
	check(hud.room_body.find_child("RoomBuyButton", true, false) != null and not g.is_room_item_purchased("reception", "reception_register"), "HUD : le module n'est pas encore acheté")
	var buy_btn := hud.room_body.find_child("RoomBuyButton", true, false) as Button
	if buy_btn != null:
		buy_btn.pressed.emit()
		await process_frame
		buy_btn = hud.room_body.find_child("RoomBuyButton", true, false) as Button
		if buy_btn != null:
			buy_btn.pressed.emit()
			await process_frame
	for i in 3:
		await process_frame
	var reg_real := world.main_props_root.get_node_or_null("Item_reception_register") as Node3D
	check(hud.room_panel.visible and g.is_room_item_purchased("reception", "reception_register") and reg_real != null and reg_real.visible and _toast_count_containing(hud, "Touchez l'objet") == 0, "HUD : un appui installe le module, le double appui ne débite pas le suivant")
	var next_ghost := world.get_module_preview_ghost()
	check(world.get_module_preview_item_id() == "reception_counter" and next_ghost != null and next_ghost.name == "ModulePreview_reception_counter", "HUD : la sélection passe au premier module non installé, son fantôme s'affiche")
	hud._on_room_tab_selected("reception_register")
	await process_frame
	check(world.get_module_preview_ghost() == null, "HUD : sélectionner un module installé n'affiche aucun fantôme")
	hud._on_room_tab_selected("reception_decor")
	await process_frame
	check(world.get_module_preview_ghost() != null, "HUD : revenir sur un module non installé réaffiche son fantôme")
	hud._close_room_panel()
	await process_frame
	check(world.get_module_preview_ghost() == null and world.module_preview_root.get_child_count() == 0, "HUD : fermer la fiche retire le fantôme")
	world.queue_free()
	hud.queue_free()
	g.queue_free()
	await process_frame
	_clean_saves()


func _staff_box(hud: GameHUD) -> VBoxContainer:
	## Fiche du portrait actuellement sélectionné dans la grille des objets.
	return hud.room_body.get_node_or_null("RoomStaffBox") as VBoxContainer

func _card_child(staff: VBoxContainer, card_name: String, child_name: String) -> Node:
	if staff == null:
		return null
	var card := staff.find_child(card_name, true, false)
	if card == null:
		return null
	return card.find_child(child_name, true, false)

func _staff_flat(staff: VBoxContainer) -> String:
	if staff == null:
		return ""
	var parts: Array = []
	for lbl in staff.find_children("*", "Label", true, false):
		parts.append((lbl as Label).text)
	return " | ".join(parts)

func _tech_staff_rows(g) -> Array:
	## Lignes des techniciens là où on les embauche : Atelier principal, ou Accueil tant que
	## l'Atelier n'est pas construit (établis hybrides).
	if g.unlocked_rooms.has("main_workshop"):
		return g.get_room_staff_rows("main_workshop")
	return g.get_room_staff_rows("reception")

func _staff_rows_all(g) -> Array:
	## Toutes les lignes de personnel, une fois chacune (Accueil + Atelier principal).
	var rows: Array = g.get_room_staff_rows("reception")
	if g.unlocked_rooms.has("main_workshop"):
		rows = rows + g.get_room_staff_rows("main_workshop")
	return rows

func _test_intro_and_resume() -> void:
	_clean_saves()
	var g := TycoonGame.new()
	root.add_child(g)
	g.setup(621)
	g.start_fresh(false)
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.setup(g, null)
	var main := QuitTestMain.new()
	main.game = g
	main.hud = hud
	root.add_child(main)
	await process_frame
	await process_frame
	check(hud.tutorial_layer.visible and hud.tutorial_layer.find_child("Lina", true, false) != null and not hud.blocks_world_input(), "début de partie : tutoriel guidé par Lina et non bloquant")
	for i in 3:
		check(hud.tutorial_hint.get_global_rect().end.y < hud.bottom_nav.get_global_rect().position.y and hud.tutorial_title.text.contains("%d/3" % (i + 1)), "tutoriel : étape %d au-dessus de la navigation" % (i + 1))
		hud.tutorial_next.pressed.emit()
		await process_frame
	check(g.tutorial_done and not hud.tutorial_layer.visible and hud.active_tab == "contracts" and hud.menu_open and g.contracts_active.is_empty(), "tutoriel : ouverture des contrats sans engagement")
	hud._close_menu()
	var real_today := g._today_number()
	check(g.shop_day() == 1 and g.shop_minutes() == 480 and hud.date_label.text == "Jour 1", "horloge : ouverture à 8 h")
	g._advance_clock(500)
	check(g.shop_minutes() == 1080 and g.time_of_day == "dusk", "horloge : crépuscule à 18 h")
	g._advance_clock(150)
	check(g.time_of_day == "night", "horloge : nuit à 21 h")
	g._advance_clock(550)
	hud._refresh_clock()
	check(g.shop_day() == 2 and hud.clock_label.text == "08:00" and hud.date_label.text == "Jour 2" and g.time_of_day == "day" and g._today_number() == real_today, "horloge : 20 min de simulation pour 24 h, calendrier des cadeaux indépendant")
	g._recent_repairs.append(Vector2(g.shop_seconds, 97))
	g._add_money_no_notify(-35)
	check(is_equal_approx(g.estimated_profit_per_minute(), 97.0), "bénéfice : investissement ponctuel ignoré")
	g.unlocked_rooms["delivery_zone"] = true
	check(is_equal_approx(g.estimated_profit_per_minute(), 157.0), "bénéfice : deux camions par minute")
	g._advance_clock(60.0)
	check(is_equal_approx(g.estimated_profit_per_minute(), 60.0), "bénéfice : retrait des anciens paiements")
	check(is_equal_approx(TycoonEconomy.operating_profit(40, 58, -1), -18.0), "bénéfice : salaires soustraits même en déficit")
	g.unlocked_rooms.erase("delivery_zone")
	main._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	main._paused_at -= 90
	main._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	var after := g.money
	main._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await process_frame
	await process_frame
	check(hud.offline_popup.visible and g.last_offline_summary.get("repairs", 0) == 1 and g.money == after, "reprise : bilan après mise en veille, gain unique")
	hud.offline_dismiss_button.pressed.emit()
	check(not hud.offline_popup.visible and g.money == after, "reprise : Continuer ne verse pas le gain deux fois")
	check(g.load_game() and g.tutorial_done and g.shop_day() == 2, "reprise : horloge et fin du guide conservées")
	g.start_fresh(false)
	await process_frame
	hud.tutorial_layer.find_child("Skip", true, false).pressed.emit()
	check(g.tutorial_done and not hud.tutorial_layer.visible and not hud.menu_open, "nouvelle partie : le guide peut être passé")
	main.free()
	hud.free()
	g.free()
	_clean_saves()

func _test_mobile_purchases() -> void:
	_clean_saves()
	var g := TycoonGame.new()
	root.add_child(g)
	g.setup(729)
	g.start_fresh(false)
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.setup(g, null)
	await process_frame
	hud.nav_buttons["shop"].pressed.emit()
	var buy := hud.rows_box.find_child("ActionButton", true, false) as Button
	check(hud.active_tab == "tools" and hud.rows_box.find_child("Row_tool_tool_screwdriver", true, false) != null and buy != null and not buy.disabled, "mobile : Atelier propose un premier achat abordable")
	if buy != null:
		buy.pressed.emit()
		var after_first := g.money
		var second := hud.rows_box.find_child("ActionButton", true, false) as Button
		check(g.purchased_ids.has("tool_screwdriver") and hud.confirm_key == "" and second != null and second != buy and not second.disabled, "mobile : achat en un appui puis suggestion suivante")
		if second != null:
			second.pressed.emit()
		check(g.money == after_first and g.purchased_ids.size() == 1, "mobile : le double appui ne dépense pas le prix du deuxième outil")
	hud._switch_tab("shop")
	g.money = 0.0
	hud._rebuild_menu_rows()
	check(hud.rows_box.find_child("InspectRoom", true, false) == null, "mobile : aucune extension hors budget suggérée")
	TestHelpers.add_full_money(g)
	TestHelpers.add_full_reputation(g)
	g.shop_level_index = g.c.shop_levels.size() - 1
	g.level = TycoonGame.PLAYER_LEVEL_MAX
	hud._rebuild_menu_rows()
	check(hud.rows_box.find_child("InspectRoom", true, false) != null, "mobile : raccourci vers la prochaine pièce accessible")
	hud.free()
	g.free()
	_clean_saves()

func _test_room_staff_hud() -> void:
	print("[4e] Embauche des employés dans la fiche pièce (Accueil, Atelier), pas dans le menu")
	_clean_saves()
	var g := TycoonGame.new()
	g.name = "RoomStaffGame"
	root.add_child(g)
	g.setup(781)
	g.start_fresh(false)
	TestHelpers.add_full_money(g)
	TestHelpers.add_full_reputation(g)
	var hud := GameHUD.new()
	hud.name = "RoomStaffHUD"
	root.add_child(hud)
	hud.setup(g, null)
	await process_frame
	check(GameHUD.TABS.size() == 5 and not hud.tab_buttons.has("employees") and g.get_menu_rows("employees").is_empty(), "personnel : plus d'onglet ni de lignes EMPLOYÉS dans le menu")
	# Accueil : caissiers + techniciens hybrides tant que l'Atelier principal est verrouillé.
	hud.open_room("reception")
	check(hud.room_buy_button != null and _staff_box(hud) == null and not hud.root.find_child("RoomSwitch", true, false), "personnel : aucun sous-menu")
	var grid := hud.room_body.find_child("RoomTabsGrid", true, false)
	for key in ["tech_hire", "cashier_hire", "desk_upgrade", "reception_counter"]:
		check(hud.room_tabs[key].get_parent() == grid, "personnel : même grille pour " + key)
	hud.room_tabs["desk_upgrade"].pressed.emit()
	await process_frame
	await process_frame
	var staff := _staff_box(hud)
	check(not g.unlocked_rooms.has("main_workshop") and g.get_room_staff_rows("storage").is_empty() and g.get_room_staff_rows("office").is_empty(), "personnel : aucune autre pièce n'embauche")
	var desk := _card_child(staff, "Row_desk_upgrade", "ActionButton") as Button
	var desk_card := staff.find_child("Row_desk_upgrade", true, false) as Control
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(18, 18)
	click.global_position = desk_card.global_position + click.position
	click.pressed = true
	desk_card.gui_input.emit(click)
	var drag := InputEventMouseMotion.new()
	drag.global_position = click.global_position + Vector2(0, 60)
	desk_card.gui_input.emit(drag)
	click.pressed = false
	desk_card.gui_input.emit(click)
	check(hud.confirm_key == "", "personnel : faire défiler la fiche ne valide aucune action")
	if desk != null and not desk.disabled:
		desk.pressed.emit()
		await process_frame
		desk = _card_child(_staff_box(hud), "Row_desk_upgrade", "ActionButton") as Button
	check(desk != null and desk.text == "CONFIRMER" and hud.confirm_key == "desk_upgrade" and hud.root.find_child("ConfirmPanel", true, false) == null, "personnel : confirmation de la caisse sur son bouton dans la fiche")
	hud.open_room("main_workshop")
	check(hud.confirm_key == "", "personnel : changer de pièce annule la confirmation de caisse")
	hud.open_room("reception")
	hud.room_tabs["desk_upgrade"].pressed.emit()
	await process_frame
	staff = _staff_box(hud)
	check(staff != null and staff.get_index() == 0 and hud.room_buy_button == null and hud.room_tabs.has("tech_hire"), "personnel : la caisse remplace la fiche du module, la grille reste accessible")
	desk_card = staff.find_child("Row_desk_upgrade", true, false)
	click.global_position = desk_card.global_position + click.position
	click.pressed = true
	desk_card.gui_input.emit(click)
	click.pressed = false
	desk_card.gui_input.emit(click)
	check(hud.confirm_key == "desk_upgrade" and hud.root.find_child("ConfirmPanel", true, false) == null, "personnel : un clic immobile sur la carte arme bien la caisse")
	hud._cancel_armed()
	hud.room_tabs["tech_hire"].pressed.emit()
	staff = _staff_box(hud)
	# Embauche d'un technicien depuis la fiche : 1er appui = armer (CONFIRMER), 2e appui = embaucher.
	var tech_btn := _card_child(staff, "Row_tech_hire", "EmployeeButton") as Button
	check(tech_btn != null and g.hired_tech_count() == 0, "personnel : bouton d'embauche technicien présent dans la fiche de l'Accueil")
	if tech_btn != null:
		tech_btn.pressed.emit()
		await process_frame
		check(g.hired_tech_count() == 0 and hud.confirm_key == "tech_hire" and hud.root.find_child("ConfirmPanel", true, false) == null and hud.room_panel.visible, "personnel : 1er appui → action armée dans la fiche, sans barre de confirmation du menu")
		staff = _staff_box(hud)
		var armed_btn := _card_child(staff, "Row_tech_hire", "EmployeeButton") as Button
		var armed_lbl := armed_btn.find_child("ActionLabel", true, false) as Label if armed_btn != null else null
		check(armed_lbl != null and armed_lbl.text == "CONFIRMER", "personnel : le bouton de la fiche passe à CONFIRMER")
		if armed_btn != null:
			armed_btn.pressed.emit()
			await process_frame
		check(g.hired_tech_count() == 1 and hud.confirm_key == "" and str(g.tech_employees()[0].role_id) == "tech_apprentice", "personnel : 2e appui → technicien embauché depuis la fiche de l'Accueil")
	# Promotion puis licenciement du technicien depuis sa carte dans la fiche.
	var eid := str(g.tech_employees()[0].id) if g.hired_tech_count() > 0 else ""
	staff = _staff_box(hud)
	var promo_btn := _card_child(staff, "Row_tech_promo_" + eid, "EmployeeButton") as Button
	var money_before := g.money
	check(promo_btn != null, "personnel : carte du technicien embauché avec bouton de promotion dans la fiche")
	if promo_btn != null:
		promo_btn.pressed.emit()
		await process_frame
		staff = _staff_box(hud)
		var promo_armed := _card_child(staff, "Row_tech_promo_" + eid, "EmployeeButton") as Button
		if promo_armed != null:
			promo_armed.pressed.emit()
			await process_frame
		check(g.hired_tech_count() == 1 and str(g.tech_employees()[0].role_id) == "tech_technician" and g.money < money_before and hud.confirm_key == "", "personnel : promotion confirmée depuis la fiche pièce")
	staff = _staff_box(hud)
	var fire_btn := _card_child(staff, "Row_tech_promo_" + eid, "FireButton") as Button
	if fire_btn != null:
		fire_btn.pressed.emit()
		await process_frame
		staff = _staff_box(hud)
		var fire_armed := _card_child(staff, "Row_tech_promo_" + eid, "FireButton") as Button
		var fire_lbl := fire_armed.find_child("ActionLabel", true, false) as Label if fire_armed != null else null
		check(fire_lbl != null and fire_lbl.text == "CONFIRMER" and g.hired_tech_count() == 1, "personnel : licenciement armé depuis la carte de la fiche (CONFIRMER)")
		if fire_armed != null:
			fire_armed.pressed.emit()
			await process_frame
		check(g.hired_tech_count() == 0 and hud.confirm_key == "", "personnel : licenciement confirmé depuis la fiche pièce")
	else:
		check(false, "personnel : bouton LICENCIER introuvable dans la fiche")
	# Changer de module ou fermer la fiche annule une confirmation en attente.
	staff = _staff_box(hud)
	var hire_btn2 := _card_child(staff, "Row_tech_hire", "EmployeeButton") as Button
	if hire_btn2 != null:
		hire_btn2.pressed.emit()
		await process_frame
		hud.room_tabs["reception_decor"].pressed.emit()
		await process_frame
		check(hud.confirm_key == "" and g.hired_tech_count() == 0, "personnel : changer de module annule la confirmation armée")
		hud.room_tabs["tech_hire"].pressed.emit()
		staff = _staff_box(hud)
		var hire_btn3 := _card_child(staff, "Row_tech_hire", "EmployeeButton") as Button
		if hire_btn3 != null:
			hire_btn3.pressed.emit()
			await process_frame
		hud._close_room_panel()
		await process_frame
		check(hud.confirm_key == "" and g.hired_tech_count() == 0 and not hud.room_panel.visible, "personnel : fermer la fiche annule la confirmation armée")
	# Un ancien bouton de module ne peut pas dépenser si un portrait est sélectionné.
	hud.open_room("reception")
	hud.room_tabs["tech_hire"].pressed.emit()
	hud._on_buy_item_pressed("reception", "reception_decor")
	check(not g.is_room_item_purchased("reception", "reception_decor"), "personnel : une action de module périmée est ignorée")
	# Atelier principal construit : les techniciens s'embauchent dans l'Atelier, plus dans l'Accueil.
	check(g.upgrade_shop() and g.unlock_room("main_workshop"), "personnel : Petit Atelier puis Atelier principal débloqué pour le test")
	await process_frame
	var reception_has_tech := false
	for row in g.get_room_staff_rows("reception"):
		if str(row.get("key", "")).begins_with("tech_"):
			reception_has_tech = true
	check(not reception_has_tech and not _find_menu_row(g.get_room_staff_rows("main_workshop"), "tech_hire").is_empty() and _find_menu_row(g.get_room_staff_rows("main_workshop"), "cashier_hire").is_empty(), "personnel : Atelier construit → techniciens dans l'Atelier principal, accueil & caissiers dans l'Accueil")
	hud.open_room("main_workshop")
	hud.room_tabs["tech_hire"].pressed.emit()
	await process_frame
	await process_frame
	var staff_w := _staff_box(hud)
	var flat_w := _staff_flat(staff_w)
	check(staff_w != null and flat_w.contains("TECHNICIENS") and not flat_w.contains("ACCUEIL & CAISSIERS") and staff_w.find_child("Row_tech_hire", true, false) != null and staff_w.find_child("Row_cashier_hire", true, false) == null, "personnel : la fiche de l'Atelier principal n'affiche que les techniciens")
	hud.open_room("reception")
	check(not hud.room_tabs.has("tech_hire"), "personnel : les portraits des techniciens ont déménagé")
	hud.room_tabs["cashier_hire"].pressed.emit()
	await process_frame
	await process_frame
	var staff_r := _staff_box(hud)
	check(staff_r != null and staff_r.find_child("Row_tech_hire", true, false) == null and staff_r.find_child("Row_cashier_hire", true, false) != null, "personnel : la fiche de l'Accueil n'affiche plus les techniciens une fois l'Atelier construit")
	hud.open_room("storage")
	await process_frame
	await process_frame
	check(_staff_box(hud) == null, "personnel : aucune section personnel dans une pièce sans employés (Réserve)")
	hud._close_room_panel()
	await process_frame
	check(_staff_box(hud) == null and not hud.room_panel.visible, "personnel : fiche fermée sans bloc personnel")
	hud.queue_free()
	g.queue_free()
	await process_frame
	_clean_saves()

func _test_sculpta_fallback() -> void:
	print("[5] Repli procédural sans GLB Sculta")
	var saved_missing: Dictionary = SculptaAssetLibrary._missing.duplicate()
	var saved_cache: Dictionary = SculptaAssetLibrary._scene_cache.duplicate()
	var glb_names: Array = []
	var sculpta_dir := DirAccess.open("res://assets/sculpta")
	if sculpta_dir != null:
		for file_name in sculpta_dir.get_files():
			if str(file_name).ends_with(".glb"):
				glb_names.append(str(file_name).get_basename())
	for model_name in glb_names:
		SculptaAssetLibrary._missing[model_name] = true
		SculptaAssetLibrary._scene_cache[model_name] = null
	var g := TycoonGame.new()
	g.name = "FallbackGame"
	root.add_child(g)
	g.setup(778)
	g.start_fresh(false)
	var world := ShopWorld.new()
	world.name = "FallbackWorld"
	root.add_child(world)
	world.setup(g)
	await process_frame
	var markers_ok := glb_names.size() >= 8
	var marker_specs := {
		"SocleRow0": [Vector3(-21.05, -0.055, 0.1), Vector3(28.1, 0.09, 8.0)],
		"SoclePark2": [Vector3(-14.05, -0.055, 8.1), Vector3(14.1, 0.09, 8.0)],
		"SocleEast": [Vector3(7.05, -0.055, 12.1), Vector3(28.1, 0.09, 32.0)],
		"FallbackForecourt": [Vector3(1.2, -0.028, -4.95), Vector3(16.2, 0.144, 1.8)],
		"FallbackAccueilApron": [Vector3(15.15, -0.028, -4.95), Vector3(11.7, 0.144, 1.8)],
		"FallbackApronFill": [Vector3(14.15, -0.028, -3.975), Vector3(13.7, 0.144, 0.15)],
		"FallbackRamp": [Vector3(-21.05, -0.0275, -4.875), Vector3(28.3, 0.145, 1.95)],
	}
	for marker in marker_specs.keys():
		var node := world.exterior_root.get_node_or_null(str(marker)) as MeshInstance3D
		var spec: Array = marker_specs[marker]
		if node == null or node.mesh == null:
			markers_ok = false
			continue
		var sz: Vector3 = node.mesh.get_aabb().size
		if node.position.distance_to(spec[0] as Vector3) > 0.01 or sz.distance_to(spec[1] as Vector3) > 0.01:
			markers_ok = false
	check(markers_ok, "repli : socle continu (3 blocs), parvis Accueil et rampe uniques, dimensions et contacts exacts")
	# Coques verrouillées et parcelles : emprise 14 × 8 jointive, murs bas (pas de bâtiment Kenney).
	var locked_ok := true
	for room in g.c.rooms:
		if str(room.id) == "reception":
			continue
		var room_root: Node3D = world.room_nodes.get(room.id)
		if room_root == null:
			locked_ok = false
			continue
		var bb := _room_mesh_aabb(room_root)
		if bb.size.x > 14.05 or bb.size.z > 8.05:
			locked_ok = false
		if not bool(room.exterior) and bb.size.y > 2.0:
			locked_ok = false
	check(locked_ok, "repli : 10 coques verrouillées et parcelles jointives dans 14 × 8 m, sans bâtiment décalé")
	# Pièces débloquées : coque procédurale identique à room_shell, emprise stricte 14 × 8.
	for room in g.c.rooms:
		if str(room.id) != "reception" and not bool(room.exterior):
			g.unlocked_rooms[str(room.id)] = true
	world._sync_rooms(true)
	await process_frame
	var unlocked_ok := true
	for room in g.c.rooms:
		if str(room.id) == "reception" or bool(room.exterior):
			continue
		var room_root: Node3D = world.room_nodes.get(room.id)
		if room_root == null:
			unlocked_ok = false
			continue
		var bb := _room_mesh_aabb(room_root)
		if bb.size.x > 14.05 or bb.size.z > 8.05 or absf(bb.position.x + 7.0) > 0.05 or absf(bb.position.z + 4.0) > 0.05:
			unlocked_ok = false
	check(unlocked_ok, "repli : 7 coques Sculta débloquées (dont l'Atelier) strictement dans 14 × 8 m (jointives, sans liseré)")
	var multimesh_lots := 0
	for mm_node in world.exterior_root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm_node as MultiMeshInstance3D
		if mmi.multimesh != null and mmi.multimesh.instance_count > 0:
			multimesh_lots += 1
	check(multimesh_lots >= 1, "extérieur : végétation regroupée en MultiMeshInstance3D (%d lots instanciés)" % multimesh_lots)
	var unlock_fx_ok := false
	for room in g.c.rooms:
		if str(room.id) == "reception" or bool(room.exterior):
			continue
		var unlocked_root: Node3D = world.room_nodes.get(room.id)
		if unlocked_root != null and unlocked_root.find_child("UnlockDust", true, false) != null:
			unlock_fx_ok = true
			break
	check(unlock_fx_ok, "déblocage : transition animée et poussière déclenchées sur les salles nouvellement débloquées")
	# Décor des pièces et extérieur : aucun GLB APK chargé, thèmes et mobilier Sculta/Kenney présents.
	var apk_nodes := 0
	var sculpta_nodes := 0
	var kenney_nodes := 0
	var themed_ok := true
	var expected_markers := {
		"main_workshop": "WorkshopWallPanel_W",
		"showroom": "ShowroomBackdrop",
		"office": "OfficeWainscot",
		"laboratory": "LabWallPanel_0",
		"premium_lab": "PremiumBackPanel*",
		"break_room": "BreakKitchenette_Body",
		"storage": "StorageSafetyBand",
	}
	for room in g.c.rooms:
		if str(room.id) == "reception" or bool(room.exterior):
			continue
		var room_root: Node3D = world.room_nodes.get(room.id)
		if room_root == null:
			themed_ok = false
			continue
		for node in room_root.find_children("*", "Node3D", true, false):
			if node.has_meta("apk_source") or node.has_meta("apk_height") or str(node.name).begins_with("ApkScreen_"):
				apk_nodes += 1
			if node.has_meta("sculpta_source"):
				sculpta_nodes += 1
			if node.has_meta("kenney_source"):
				kenney_nodes += 1
		var marker := str(expected_markers.get(str(room.id), ""))
		if marker != "" and room_root.find_child(marker, true, false) == null:
			themed_ok = false
	for node in world.exterior_root.find_children("*", "Node3D", true, false):
		if node.has_meta("apk_source") or node.has_meta("apk_height") or str(node.name).begins_with("ApkScreen_"):
			apk_nodes += 1
		if node.has_meta("sculpta_source"):
			sculpta_nodes += 1
		if node.has_meta("kenney_source"):
			kenney_nodes += 1
	check(apk_nodes == 0 and themed_ok and kenney_nodes >= 8, "décor pièces et extérieur : 0 GLB APK, thèmes des 7 salles (dont l'Atelier) présents, %d Kenney (Sculta désactivé dans ce test)" % kenney_nodes)
	# Remplacements procéduraux originaux de la boutique et des établis (aucun GLB APK).
	var original_props_ok := world.find_child("WallToolRackPrecision", true, false) != null and world.find_child("WallToolRackPower", true, false) != null and world.find_child("WallArt_Skyline", true, false) != null and world.find_child("WallArt_Blueprint", true, false) != null and world.find_child("WallArt_Maintenance", true, false) != null and world.find_child("WallWindow_North", true, false) != null and world.find_child("WallWindow_South", true, false) != null and world.find_child("VendingMachine", true, false) != null
	for bench_node in world.bench_visuals.values():
		if (bench_node as Node).find_child("BenchTools", true, false) == null:
			original_props_ok = false
	check(original_props_ok, "repli : décor de boutique et outils d'établi remplacés par des modèles procéduraux originaux (racks, cadres, fenêtres, distributeur)")
	# Marquages au sol : pictogrammes blancs originaux chargés depuis assets/ui/room_icons.
	var floor_icons_ok := true
	for room in g.c.rooms:
		if str(room.id) == "reception" or bool(room.exterior):
			continue
		var room_root: Node3D = world.room_nodes.get(room.id)
		var picto := room_root.find_child("FloorPicto", true, false) as MeshInstance3D if room_root != null else null
		if picto == null or not (picto.material_override is StandardMaterial3D):
			floor_icons_ok = false
			continue
		var icon_mat := picto.material_override as StandardMaterial3D
		if icon_mat.albedo_texture == null or not str(icon_mat.albedo_texture.resource_path).begins_with("res://assets/ui/room_icons/"):
			floor_icons_ok = false
	check(floor_icons_ok, "marquages au sol : pictogrammes originaux assets/ui/room_icons pour chaque pièce intérieure")
	# Repli du mobilier de pause quand Sculta manque : table et 2 chaises basculent sur Kenney, sans APK.
	var item_def := {"id": "break_table", "type": "table", "color": Color(0.45, 0.38, 0.28), "scale": Vector3(1, 1, 1)}
	var fallback_table: Node3D = world._create_room_item_base(item_def)
	var fallback_apk := 0
	var fallback_kenney := 0
	for node in fallback_table.find_children("*", "Node3D", true, false):
		if node.has_meta("apk_height") or node.has_meta("apk_source"):
			fallback_apk += 1
		if node.has_meta("kenney_source"):
			fallback_kenney += 1
	var table_fallback_ok: bool = fallback_table.get_child_count() >= 1 and fallback_apk == 0 and fallback_kenney >= 3
	fallback_table.free()
	check(table_fallback_ok, "repli mobilier de pause : table et 2 chaises Kenney sans aucun modèle APK")
	world.queue_free()
	g.queue_free()
	await process_frame
	SculptaAssetLibrary._missing = saved_missing
	SculptaAssetLibrary._scene_cache = saved_cache
