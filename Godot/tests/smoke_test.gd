extends SceneTree
## Test de fumée headless : simulation pure, sauvegarde, progression, monde 3D et HUD.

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

func _clean_saves() -> void:
	var cleaner := TycoonGame.new()
	cleaner.delete_save_files()
	cleaner.free()

func _walk_to(world: ShopWorld, walker: CharacterVisual, target: Vector3, delta: float, speed: float, max_steps: int) -> bool:
	for i in max_steps:
		if world._customer_walk(walker, target, delta, speed):
			return walker.global_position.distance_to(target) < 0.08
	return false

func _find_menu_row(rows: Array, key: String) -> Dictionary:
	for raw in rows:
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("key", "")) == key:
			return raw
	return {}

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

func _child_count_at(parent: Node, pos: Vector3, mirror_xz: bool = false, tol: float = 0.02) -> int:
	## Compte les nœuds 3D enfants placés à cette position (option : symétrie ±X et ±Z).
	if parent == null:
		return 0
	var n := 0
	for ch in parent.get_children():
		if not (ch is Node3D):
			continue
		var p: Vector3 = (ch as Node3D).position
		var dx := absf(absf(p.x) - absf(pos.x)) if mirror_xz else absf(p.x - pos.x)
		var dz := absf(absf(p.z) - absf(pos.z)) if mirror_xz else absf(p.z - pos.z)
		if dx <= tol and absf(p.y - pos.y) <= tol and dz <= tol:
			n += 1
	return n

func _child_count_box_height(parent: Node, height: float, tol: float = 0.005) -> int:
	## Compte les boîtes (BoxMesh) enfants dont la hauteur vaut height.
	if parent == null:
		return 0
	var n := 0
	for ch in parent.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is BoxMesh:
			if absf(((ch as MeshInstance3D).mesh as BoxMesh).size.y - height) <= tol:
				n += 1
	return n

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

func _sign_star_mesh_count(ext: Node) -> int:
	## Maillages des étoiles de l'enseigne : 4 barres + 1 cœur par étoile, à y = 0,86.
	if ext == null:
		return 0
	var n := 0
	for ch in ext.get_children():
		if ch is MeshInstance3D and absf((ch as Node3D).position.y - 0.86) <= 0.01:
			n += 1
	return n

func _child_text_count(parent: Node, text: String) -> int:
	## Compte les Label3D enfants portant exactement ce texte (détecte les doublons).
	if parent == null:
		return 0
	var n := 0
	for ch in parent.get_children():
		if ch is Label3D and (ch as Label3D).text == text:
			n += 1
	return n

func _pet_button_ok(btn: Button, texture_name: String, fallback_color: Color) -> bool:
	## Bouton d'action PET : exige la texture 9-slice quand le sprite décompilé existe,
	## sinon accepte le repli StyleBoxFlat de même couleur.
	if btn == null:
		return false
	var sb := btn.get_theme_stylebox("normal")
	if ApkAssetLibrary.sprite_texture("prison_" + texture_name.get_basename()) != null:
		return sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null and str((sb as StyleBoxTexture).texture.resource_path).ends_with(texture_name)
	return sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.is_equal_approx(fallback_color)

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
	_test_player_level_bonus()
	_test_save_load()
	_test_progression_and_actions()
	_test_zone_staffing()
	_test_renovation_plan()
	_test_reception_needs()
	_test_express_orders()
	_test_audit_regressions()
	_test_tycoon_meta()
	_test_repair_pass()
	_test_parts_policy()
	_test_local_missions()
	_test_quality_controls()
	await _test_world_and_hud()
	await _test_upgrade_visuals()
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
	g4.add_full_money()
	g4.add_full_reputation()
	g4.upgrade_shop()
	g4.upgrade_shop()
	g4.unlock_room("storage")
	g4.purchase_workbench()
	g4.hire_technician("tech_intern")
	g4.bench_jobs["bench_2"] = {"job_id": "job_pause", "customer_id": "cust_pause", "device_id": str(g4.c.devices[0].id), "base_time": 100.0, "remaining": 100.0, "price": 10.0, "quoted": 10.0}
	g4._tick_benches(1.0)
	check(is_equal_approx(float(g4.bench_jobs["bench_2"].remaining), 100.0), "établi sans technicien : réparation en pause")
	g4.delete_save_files()
	g4.free()
	for tab in ["shop", "workbenches", "employees", "training", "tools", "contracts", "system"]:
		var rows: Array = game.get_menu_rows(tab)
		check(rows.size() >= 2, "onglet %s : %d lignes" % [tab, rows.size()])
	game.free()

func _make_test_customer(id: String, device_id: String) -> Dictionary:
	return {"id": id, "name": id, "arrived": true, "is_in_intake": false, "intake_complete": false, "checkout_pending": false, "checkout_ready": false, "checkout_timer": 0.0, "arrival_timer": 0.0, "device_ids": [device_id], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0, "budget": 1.0, "rep_mult": 1.0, "patience_mult": 1.0, "place": {"kind": "queue", "index": 0}, "segment_id": "segment_individuals"}

func _test_loop_start_fixes() -> void:
	print("[1b] Début de boucle : accueil, 2e établi, licenciement, salaires")
	_clean_saves()
	# Accueil : un caissier accepte un client en file même si les sièges sont pleins et l'établi occupé.
	var g := TycoonGame.new()
	g.setup(1234)
	g.start_fresh(false)
	check(g.hire_cashier("cashier_starter"), "accueil : caissier embauché")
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
	check(str(slot2.get("gating_room", "")) == "main_workshop" and g2.room_def("main_workshop").slots.has("bench_2") and not g2.room_def("storage").slots.has("bench_2"), "2e établi : emplacement rattaché à l'Atelier principal")
	check(g2.is_room_unlocked_for_slot("bench_2") and not g2.can_unlock_room("storage"), "2e établi : accessible sans la Réserve")
	var b1_pos: Vector2 = g2.slot_def("bench_1").pos
	check(slot2.pos.distance_to(b1_pos) >= 1.8 and absf(slot2.pos.x) <= 6.2 and absf(slot2.pos.y) <= 3.3, "2e établi : posé dans l'Atelier principal, espacé du 1er")
	g2.money = 500.0 + 800.0
	check(g2.upgrade_shop() and g2.shop_level_index == 1, "2e établi : passage au Petit Atelier (500 €)")
	check(g2.purchase_workbench() and g2.bench_levels.has("bench_2") and is_zero_approx(g2.money), "2e établi : acheté dès le Petit Atelier (1 300 € au total)")
	check(str(g2.next_free_bench_slot().get("id", "")) == "bench_3" and not g2.is_room_unlocked_for_slot("bench_3"), "3e établi : toujours lié à la Réserve")
	var no_overlap := true
	var item_sizes := {"table": Vector2(1.1, 0.72), "monitor": Vector2(1.0, 0.62), "machine": Vector2(0.85, 0.6), "bench": Vector2(1.2, 0.65), "plant": Vector2(0.84, 0.84), "cabinet": Vector2(1.0, 0.62), "shelf": Vector2(1.55, 0.62), "chair": Vector2(0.66, 0.64)}
	for it in g2.room_build_items("main_workshop"):
		var sz: Vector2 = item_sizes.get(str(it.type), Vector2(0.8, 0.8)) * Vector2(float(it.scale.x), float(it.scale.z))
		var frect := Rect2(float(it.local.x) - sz.x * 0.5, float(it.local.y) - sz.y * 0.5, sz.x, sz.y)
		if frect.intersects(Rect2(slot2.pos.x - 0.79, slot2.pos.y - 0.41, 1.58, 0.85)):
			no_overlap = false
	check(no_overlap, "2e établi : aucun chevauchement avec le mobilier de l'Atelier principal")
	g2.delete_save_files()
	g2.free()

	# Licenciement : le premier technicien peut être licencié, le gérant gratuit revient.
	var g3 := TycoonGame.new()
	g3.setup(2468)
	g3.start_fresh(false)
	check(str(g3.bench_staff.get("bench_1", "")) == TycoonGame.FREE_AGENT, "licenciement : gérant gratuit présent au départ")
	check(g3.hire_technician("tech_intern") and not g3.bench_staff.values().has(TycoonGame.FREE_AGENT), "licenciement : le premier technicien remplace le gérant gratuit")
	var tech_id := str(g3.tech_employees()[0].id)
	var fire_row: Dictionary = {}
	for row in g3.get_menu_rows("employees"):
		if str(row.get("key", "")) == "tech_fire_" + tech_id:
			fire_row = row
	check(not fire_row.is_empty() and bool(fire_row.get("danger", false)) and str(fire_row.get("button", "")) == "LICENCIER", "licenciement : ligne dédiée avec confirmation dans l'onglet Employés")
	g3.bench_jobs["bench_1"] = {"job_id": "job_fire", "customer_id": "cust_fire", "device_id": dev_id, "base_time": 10.0, "remaining": 5.0, "price": 10.0, "quoted": 10.0, "material_cost": 0.0}
	check(g3.fire_employee(tech_id), "licenciement : premier technicien licencié")
	check(g3.tech_employees().is_empty() and g3.bench_jobs.get("bench_1") == null, "licenciement : technicien retiré et réparation en cours libérée")
	check(str(g3.bench_staff.get("bench_1", "")) == TycoonGame.FREE_AGENT and g3.is_bench_staffed("bench_1"), "licenciement : le gérant gratuit reprend l'établi 1")
	var can_rehire := false
	for row in g3.get_menu_rows("employees"):
		if str(row.get("key", "")) == "tech_hire" and bool(row.get("can_act", false)):
			can_rehire = true
	check(can_rehire, "licenciement : embauche de nouveau possible")
	g3.delete_save_files()
	g3.free()

	# Salaires : affichés et annoncés par minute.
	var g4 := TycoonGame.new()
	g4.setup(1357)
	g4.start_fresh(false)
	var hire_subs: Array = []
	for tab in ["shop", "workbenches", "employees", "training", "tools", "contracts", "system"]:
		for row in g4.get_menu_rows(tab):
			if str(row.get("key", "")) in ["tech_hire", "cashier_hire"]:
				hire_subs.append(str(row.get("subtitle", "")))
	check(hire_subs.size() == 2 and str(hire_subs[0]).contains("/min") and str(hire_subs[1]).contains("/min") and not str(hire_subs[0]).contains("/jour") and not str(hire_subs[1]).contains("/jour"), "salaires : embauche affichée par minute")
	check(str(hire_subs[0]).contains("remplace le gérant gratuit"), "salaires : l'embauche du 1er technicien annonce le remplacement du gérant gratuit")
	var toasts: Array = []
	g4.toast_requested.connect(func(text, _kind): toasts.append(str(text)))
	check(g4.hire_technician("tech_intern"), "salaires : technicien embauché pour le test")
	var tech_row_sub := ""
	for row in g4.get_menu_rows("employees"):
		if str(row.get("key", "")).begins_with("tech_promo_") or str(row.get("key", "")).begins_with("tech_level_"):
			tech_row_sub = str(row.get("subtitle", ""))
	check(tech_row_sub.contains("Salaire") and tech_row_sub.contains("/min") and not tech_row_sub.contains("/jour"), "salaires : fiche employé par minute (%s)" % tech_row_sub)
	check(g4.upgrade_technician(str(g4.tech_employees()[0].id)), "salaires : montée de niveau du technicien")
	var wage_toast := ""
	for t in toasts:
		if str(t).contains("salaire"):
			wage_toast = str(t)
	check(wage_toast.contains("/min") and not wage_toast.contains("/jour"), "salaires : toast de niveau par minute (%s)" % wage_toast)
	var jour_hits := 0
	for tab in ["shop", "workbenches", "employees", "training", "tools", "contracts", "system"]:
		for row in g4.get_menu_rows(tab):
			for field in ["title", "subtitle", "price", "reason"]:
				if str(row.get(field, "")).contains("/jour"):
					jour_hits += 1
	check(jour_hits == 0, "salaires : aucun libellé « /jour » dans les menus")
	g4.delete_save_files()
	g4.free()

	# Licenciement d'un caissier pendant un encaissement : le gérant gratuit reprend et encaisse.
	var g5 := TycoonGame.new()
	g5.setup(9753)
	g5.start_fresh(false)
	check(g5.hire_cashier("cashier_starter"), "encaissement : caissier embauché")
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
	check(g6.hire_technician("tech_intern"), "reprise : technicien embauché")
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
	print("[1c] Plafonds qualité/réputation, segments et seuils")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(505)
	g.start_fresh(false)
	var dev: Dictionary = g.c.devices[0]
	g._report_repair_operations(dev, 2.0, 0.0, str(dev.id))
	var rating_q2 := float(g.ops.review_history[0].rating)
	g._report_repair_operations(dev, 9.0, 0.0, str(dev.id))
	var rating_q9 := float(g.ops.review_history[0].rating)
	check(is_equal_approx(rating_q2, rating_q9) and rating_q9 <= 3.05, "note : qualité au-delà de ×2 sans effet, plafond bas sans patience (%.2f)" % rating_q9)
	check(int(g.ops.pending_warranty) == 2, "note : qualité maximale sans patience déclenche la garantie")
	check(int(g.ops.word_of_mouth_count) == 0, "note : qualité maximale sans patience ne déclenche pas le bouche-à-oreille")
	check(absf(g.reputation - 5.0) < 0.01, "réputation : avis <3,3 = -2,5 chacun (échelle ×10)")
	g.reputation = 100.0
	g._resolve_warranty()
	check(absf((100.0 - g.reputation) - 6.0) < 0.01, "réputation : garantie -6 (échelle ×10)")
	g.delete_save_files()
	g.free()

	var p := TycoonGame.new()
	p.setup(506)
	p.start_fresh(false)
	var dev_p: Dictionary = p.c.devices[0]
	p._report_repair_operations(dev_p, 2.0, 0.0, str(dev_p.id))
	var rating_sat0 := float(p.ops.review_history[0].rating)
	p._report_repair_operations(dev_p, 2.0, 0.5, str(dev_p.id))
	var rating_sat05 := float(p.ops.review_history[0].rating)
	p._report_repair_operations(dev_p, 2.0, 1.0, str(dev_p.id))
	var rating_sat1 := float(p.ops.review_history[0].rating)
	check(rating_sat0 < rating_sat05 and rating_sat05 < rating_sat1 and rating_sat1 - rating_sat0 >= 1.95, "avis : la note dépend encore de la patience (0 → %.2f, 0,5 → %.2f, 1 → %.2f)" % [rating_sat0, rating_sat05, rating_sat1])
	check(rating_sat0 < 3.4 and rating_sat1 >= 4.2 and int(p.ops.word_of_mouth_count) == 1, "avis : patience nulle → garantie, patience pleine → avis positif et bouche-à-oreille")
	p.delete_save_files()
	p.free()

	var c := TycoonGame.new()
	c.setup(507)
	c.start_fresh(false)
	check(is_equal_approx(c.quality_rep_multiplier(0.7), TycoonGame.QUALITY_REP_MIN) and is_equal_approx(c.quality_rep_multiplier(2.0), TycoonGame.QUALITY_REP_MAX) and is_equal_approx(c.quality_rep_multiplier(9.0), TycoonGame.QUALITY_REP_MAX), "réputation : multiplicateur de qualité borné (×0,8..×1,25)")
	for t in c.c.trainings:
		c.completed_trainings[str(t.id)] = true
	for key in ["tools", "machines", "research"]:
		for item in c.c[key]:
			c.purchased_ids[str(item.id)] = true
	var qmod := 1.0 + c.total_quality_bonus()
	check(qmod >= TycoonGame.QUALITY_FACTOR_MAX, "réputation : bonus de qualité cumulé élevé (×%.2f)" % qmod)
	check(is_equal_approx(c.quality_rep_multiplier(qmod), TycoonGame.QUALITY_REP_MAX), "réputation : gain de qualité plafonné à ×1,25")
	var dev_c: Dictionary = c.c.devices[0]
	var rep_seen: Array = [0.0]
	c.repair_paid.connect(func(_b, _p, r, _x, _cn, _dn): rep_seen[0] = r)
	var cust_c := _make_test_customer("cust_rep_cap", str(dev_c.id))
	cust_c.intake_complete = true
	cust_c.rep_mult = 3.0
	c.customers.append(cust_c)
	c.bench_levels["bench_1"] = c.c.bench_tiers.size() - 1
	c.hire_technician("tech_intern")
	c.employees[0].quality = 2.0
	c.bench_completed["bench_1"] = {"job_id": "job_rep_cap", "customer_id": "cust_rep_cap", "device_id": str(dev_c.id), "base_time": 1.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "in_progress"}
	c._complete_checkout("bench_1", "cust_rep_cap")
	var expected_max := float(dev_c.rep) * TycoonGame.MAX_SEGMENT_REP_MULT * TycoonGame.QUALITY_REP_MAX
	check(rep_seen[0] > 0.0 and absf(float(rep_seen[0]) - expected_max) <= 0.001, "réputation : gain par réparation plafonné (%.3f ≤ %.3f)" % [float(rep_seen[0]), expected_max])
	var low := TycoonGame.new()
	low.setup(511)
	low.start_fresh(false)
	var dev_low: Dictionary = low.c.devices[0]
	var low_rep_seen: Array = [0.0]
	low.repair_paid.connect(func(_b, _p, r, _x, _cn, _dn): low_rep_seen[0] = r)
	var cust_low := _make_test_customer("cust_rep_low", str(dev_low.id))
	cust_low.intake_complete = true
	low.customers.append(cust_low)
	low.bench_completed["bench_1"] = {"job_id": "job_rep_low", "customer_id": "cust_rep_low", "device_id": str(dev_low.id), "base_time": 1.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "in_progress"}
	low._complete_checkout("bench_1", "cust_rep_low")
	var expected_low := float(dev_low.rep) * low.quality_rep_multiplier(1.0)
	check(float(low_rep_seen[0]) > 0.0 and float(low_rep_seen[0]) < expected_max and absf(float(low_rep_seen[0]) - expected_low) <= 0.001, "réputation : gain sous le plafond dépend encore de la qualité (%.3f < %.3f)" % [float(low_rep_seen[0]), expected_max])
	low.free()

	var max_budget := 0.0
	var max_rep_mult := 0.0
	for seg in c.c.segments:
		max_budget = maxf(max_budget, float(seg.budget))
		max_rep_mult = maxf(max_rep_mult, float(seg.rep_mult))
	check(max_budget <= TycoonGame.MAX_SEGMENT_BUDGET + 0.001 and max_rep_mult <= TycoonGame.MAX_SEGMENT_REP_MULT + 0.001, "segments : budgets ≤ ×2,0 et multiplicateurs ≤ ×1,5 (max ×%.2f / ×%.2f)" % [max_budget, max_rep_mult])
	var seg_helper := c.clamp_segment_stats({"budget": 5.0, "rep_mult": 3.0, "patience_mult": 0.0})
	check(is_equal_approx(float(seg_helper.budget), TycoonGame.MAX_SEGMENT_BUDGET) and is_equal_approx(float(seg_helper.rep_mult), TycoonGame.MAX_SEGMENT_REP_MULT) and float(seg_helper.patience_mult) >= 0.1, "segments : clamp unique au spawn, au chargement et au checkout")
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
	check(bad_thresholds == 0 and is_equal_approx(max_threshold, TycoonGame.MAX_REPUTATION), "seuils : tous dans [0, %d] et seuil final de boutique au plafond (%.0f)" % [int(TycoonGame.MAX_REPUTATION), max_threshold])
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
	check(cap.add_full_reputation() and is_equal_approx(cap.reputation, TycoonGame.MAX_REPUTATION), "réputation : outil de test au plafond")
	check(is_equal_approx(cap.effective_spawn_interval(), TycoonGame.MIN_SPAWN_INTERVAL), "demande : cadence au minimum au plafond de réputation")
	check(cap.effective_max_queue() == 25, "demande : file d'attente bornée au plafond (25)")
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

	var old := TycoonGame.new()
	old.setup(512)
	old.start_fresh(false)
	var dev_old: Dictionary = old.c.devices[0]
	var old_cust := _make_test_customer("cust_old_seg", str(dev_old.id))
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
		old_cust_ok = is_equal_approx(float(cust_ld.budget), TycoonGame.MAX_SEGMENT_BUDGET) and is_equal_approx(float(cust_ld.rep_mult), TycoonGame.MAX_SEGMENT_REP_MULT)
	check(old_loaded_ok and old_cust_ok, "segments : ancien client sauvegardé (budget ×5, rép. ×3) ramené aux plafonds au chargement")
	old.delete_save_files()
	old.free()
	old_loaded.free()

	var full := TycoonGame.new()
	full.setup(510)
	full.start_fresh(false)
	full.add_full_money()
	full.add_full_reputation()
	for i in 6:
		full.upgrade_shop()
	check(full.shop_level_index == 6, "progression : les 6 améliorations de boutique passent au plafond de réputation")
	for pass_i in 5:
		for t in full.c.trainings:
			if not full.completed_trainings.has(str(t.id)):
				full.complete_training(str(t.id))
	for pass_i in 4:
		for item in full.c.tools:
			full.purchase_tool(str(item.id))
		for item in full.c.machines:
			full.purchase_machine(str(item.id))
		for item in full.c.research:
			full.purchase_research(str(item.id))
	var unlocked_rooms_count := 0
	for pass_i in 8:
		full.add_full_money()
		for room in full.c.rooms:
			var rid := str(room.id)
			if rid == "main_workshop" or full.unlocked_rooms.has(rid):
				continue
			if full.unlock_room(rid):
				unlocked_rooms_count += 1
			while full.can_purchase_room_item(rid):
				full.purchase_room_item(rid)
	check(unlocked_rooms_count == full.c.rooms.size() - 1, "progression : les %d pièces se débloquent au plafond de réputation" % (full.c.rooms.size() - 1))
	var started_contracts := 0
	for ct in full.c.contracts:
		if full.start_contract(str(ct.id)):
			started_contracts += 1
	check(started_contracts == full.c.contracts.size(), "progression : les %d contrats démarrent au plafond de réputation" % full.c.contracts.size())
	full.delete_save_files()
	full.free()

func _simulate_bench_gain(extra_bench: bool, customer_count: int) -> Dictionary:
	var g := TycoonGame.new()
	g.setup(620 if extra_bench else 619)
	g.start_fresh(false)
	g.add_full_money()
	g.add_full_reputation()
	g.upgrade_shop()
	g.purchase_workbench()
	g.hire_technician("tech_intern")
	g.hire_technician("tech_intern")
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

func _test_demand_cadence_and_bench_gain() -> void:
	print("[1d] Demande : cadence, téléphone additif, paliers et 2e établi")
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
	g.shop_level_index = 3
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
	full.add_full_money()
	full.add_full_reputation()
	for i in range(6):
		full.upgrade_shop()
	full.upgrade_cash_desk()
	full.upgrade_cash_desk()
	var hired_all := true
	for i in range(4):
		hired_all = full.hire_cashier("cashier_starter") and hired_all
	check(hired_all and full.hired_cashier_count() == 4, "cadence : 4 caissiers embauchés (siège + caisse haute performance)")
	var cash_ids: Array = []
	for emp in full.cashier_employees():
		cash_ids.append(str(emp.id))
	var promo_ok := full.promote_cashier("cashier_regular", str(cash_ids[0])) and full.promote_cashier("cashier_senior", str(cash_ids[0]))
	check(promo_ok and is_equal_approx(full.phone_bonus(), 0.2), "cadence : bonus téléphone de la caisse/chef d'accueil (%.2f)" % full.phone_bonus())
	var base_cap_interval := full.current_spawn_interval()
	full.ops.active_market_event = "event_smartphone_rush"
	full.ops.word_of_mouth_count = 6
	var expected_interval := maxf(full.effective_min_arrival_gap(), full.effective_spawn_interval() / (1.35 * 1.45 * (1.0 + 4 * 0.15 + 0.2)))
	var boosted_interval := full.current_spawn_interval()
	var expected_base := full.effective_spawn_interval() / (1.0 + 4 * 0.15 + 0.2)
	check(is_equal_approx(base_cap_interval, expected_base) and is_equal_approx(boosted_interval, expected_interval) and boosted_interval < base_cap_interval and boosted_interval < TycoonGame.BASE_ARRIVAL_GAP, "cadence : bonus de demande réellement appliqués sans plancher fixe (%.2f s → %.2f s)" % [base_cap_interval, boosted_interval])
	check(full.phone_call_interval() < 30.0 and full.phone_call_interval() >= TycoonGame.MIN_PHONE_INTERVAL, "téléphone : cadence accélérée par caissiers et bonus (%.2f s, plancher %.1f s)" % [full.phone_call_interval(), TycoonGame.MIN_PHONE_INTERVAL])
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
	check(spawn_times.size() >= 4 and spawn_gap >= TycoonGame.MIN_ARRIVAL_GAP - 0.001 and spawn_gap < 2.5, "cadence : _tick_spawn enchaîne %d arrivées, écart %.2f s sous l'ancien plancher de 8 s" % [spawn_times.size(), spawn_gap])
	full.delete_save_files()
	full.free()

	var p := TycoonGame.new()
	p.setup(608)
	p.start_fresh(false)
	var capg := TycoonGame.new()
	capg.setup(611)
	capg.start_fresh(false)
	capg.add_full_reputation()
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

	var phone_ok := p.hire_cashier("cashier_starter")
	var starter_interval := p.phone_call_interval()
	var p_cash := str(p.cashier_employees()[0].id)
	phone_ok = p.promote_cashier("cashier_regular", p_cash) and phone_ok
	check(phone_ok and p.phone_call_interval() < starter_interval and is_equal_approx(starter_interval, 37.5), "téléphone : un caissier accéléré par la promotion (%.2f → %.2f s)" % [starter_interval, p.phone_call_interval()])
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
	var sim_ok := sim.hire_cashier("cashier_starter")
	sim.phone_timer = 0.0
	sim.spawn_timer = 3.0
	var t := 0.0
	while t < 3.1:
		sim.tick(0.1)
		t += 0.1
	check(sim_ok and sim.customer_counter >= 2, "cadence : appel téléphonique + arrivée normale = %d clients en %.1f s" % [sim.customer_counter, t])
	sim.delete_save_files()
	sim.free()

	var b := TycoonGame.new()
	b.setup(610)
	b.start_fresh(false)
	var basic_tier: Dictionary = b.c.bench_tiers[0]
	var top_tier: Dictionary = b.c.bench_tiers[b.c.bench_tiers.size() - 1]
	check(is_equal_approx(b.repair_speed_multiplier("bench_1"), 1.0) and is_equal_approx(b.repair_quality_modifier("bench_1"), 1.0), "établis : facteurs de base ×1,00 sans bonus")
	for tr in b.c.trainings:
		b.completed_trainings[str(tr.id)] = true
	for key in ["tools", "machines", "research"]:
		for item in b.c[key]:
			b.purchased_ids[str(item.id)] = true
	var speed_basic := b.repair_speed_multiplier("bench_1")
	var quality_basic := b.repair_quality_modifier("bench_1")
	b.bench_levels["bench_1"] = b.c.bench_tiers.size() - 1
	var speed_top := b.repair_speed_multiplier("bench_1")
	var quality_top := b.repair_quality_modifier("bench_1")
	check(is_equal_approx(speed_top / speed_basic, float(top_tier.speed) / float(basic_tier.speed)) and speed_top / speed_basic >= 1.5, "établis : palier de vitesse entier sous les bonus globaux (×%.2f → ×%.2f, rapport ×%.2f)" % [speed_basic, speed_top, speed_top / speed_basic])
	check(is_equal_approx(quality_basic, 1.0 + b.global_quality_bonus()) and b.global_quality_bonus() < TycoonGame.MAX_GLOBAL_QUALITY_BONUS and b.quality_factor(quality_top) > b.quality_factor(quality_basic), "établis : palier de qualité encore utile sous les bonus globaux (facteur %.2f → %.2f)" % [b.quality_factor(quality_basic), b.quality_factor(quality_top)])
	check(b.global_quality_bonus(5.0) > b.global_quality_bonus(4.0) and b.global_quality_bonus(1000.0) <= TycoonGame.MAX_GLOBAL_QUALITY_BONUS + 0.0001, "qualité globale : apport croissant sans pallier nul (%.4f → %.4f, borne %.2f)" % [b.global_quality_bonus(4.0), b.global_quality_bonus(5.0), TycoonGame.MAX_GLOBAL_QUALITY_BONUS])
	b.hire_technician("tech_intern")
	b.employees[0].quality = 1.15
	b.bench_levels["bench_1"] = 0
	var quality_senior_basic := b.repair_quality_modifier("bench_1")
	b.bench_levels["bench_1"] = b.c.bench_tiers.size() - 1
	var quality_senior_top := b.repair_quality_modifier("bench_1")
	check(b.quality_factor(quality_senior_basic) < 1.0 and b.quality_factor(quality_senior_top) > b.quality_factor(quality_senior_basic), "établis : palier de qualité utile même avec un technicien qualité ×1,15 (facteur %.2f → %.2f)" % [b.quality_factor(quality_senior_basic), b.quality_factor(quality_senior_top)])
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
	check(int(run_one.served) == 8 and int(run_two.served) == 8 and int(run_one.staffed) == 1 and int(run_two.staffed) == 2, "établi supplémentaire : 8 clients servis avec 1 puis 2 établis actifs (même opérateur stagiaire)")
	check(t_two < t_one * 0.80, "établi supplémentaire : 8 clients servis en %.1f s avec 2 établis au lieu de %.1f s avec 1 (gain %.0f %%)" % [t_two, t_one, (1.0 - t_two / maxf(0.1, t_one)) * 100.0])

func _test_player_level_bonus() -> void:
	print("[1e] Niveau du joueur : bonus permanent de vitesse")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(630)
	g.start_fresh(false)
	var level_events: Array = []
	var toasts: Array = []
	g.level_up.connect(func(n): level_events.append(int(n)))
	g.toast_requested.connect(func(text, _kind): toasts.append(str(text)))
	check(g.level == 1 and is_zero_approx(g.player_level_speed_bonus()) and g.xp_progress_in_level() == 0 and not g.player_level_is_maxed(), "niveau : départ niveau 1, bonus nul, barre XP vide")
	var base_speed := g.repair_speed_multiplier("bench_1")
	var step_pct := int(round(TycoonGame.PLAYER_LEVEL_SPEED_STEP * 100.0))
	g._add_xp_no_notify(TycoonGame.XP_PER_LEVEL - 1)
	check(g.level == 1 and level_events.is_empty() and is_zero_approx(g.player_level_speed_bonus()) and toasts.is_empty(), "niveau : 99 XP sans montée de niveau ni toast")
	g._add_xp_no_notify(1)
	var lvl2_speed := g.repair_speed_multiplier("bench_1")
	var lvl2_toast := str(toasts[toasts.size() - 1]) if not toasts.is_empty() else ""
	check(g.level == 2 and level_events == [2] and is_equal_approx(g.player_level_speed_bonus(), TycoonGame.PLAYER_LEVEL_SPEED_STEP) and g.xp_progress_in_level() == 0 and is_equal_approx(lvl2_speed, base_speed * (1.0 + TycoonGame.PLAYER_LEVEL_SPEED_STEP)), "niveau : niveau 2 → +%d %% de vitesse réelle (×%.3f → ×%.3f)" % [step_pct, base_speed, lvl2_speed])
	check(lvl2_toast.contains("Niveau 2 atteint") and lvl2_toast.contains("+%d %% vitesse" % step_pct), "niveau : toast annonce le bonus (%s)" % lvl2_toast)
	g._add_xp_no_notify(TycoonGame.XP_PER_LEVEL * (TycoonGame.PLAYER_LEVEL_MAX + 2))
	var maxed_speed := g.repair_speed_multiplier("bench_1")
	var max_toast := str(toasts[toasts.size() - 1]) if not toasts.is_empty() else ""
	var max_pct := int(round(TycoonGame.PLAYER_LEVEL_SPEED_MAX * 100.0))
	check(g.level == TycoonGame.PLAYER_LEVEL_MAX and g.player_level_is_maxed() and is_equal_approx(g.player_level_speed_bonus(), TycoonGame.PLAYER_LEVEL_SPEED_MAX) and g.xp_progress_in_level() == TycoonGame.XP_PER_LEVEL and g.xp_remaining_in_level() == 0, "niveau : plafond niveau %d → bonus +%d %% et barre XP pleine" % [TycoonGame.PLAYER_LEVEL_MAX, max_pct])
	check(is_equal_approx(maxed_speed, base_speed * (1.0 + TycoonGame.PLAYER_LEVEL_SPEED_MAX)), "niveau : bonus plafonné appliqué à la vitesse (×%.3f → ×%.3f)" % [base_speed, maxed_speed])
	check(max_toast.contains("Niveau maximum %d atteint" % TycoonGame.PLAYER_LEVEL_MAX) and max_toast.contains("+%d %% vitesse" % max_pct), "niveau : toast de niveau maximum annonce +%d %% (%s)" % [max_pct, max_toast])
	var events_before := level_events.size()
	var toasts_before := toasts.size()
	g._add_xp_no_notify(500)
	check(g.xp == TycoonGame.XP_FOR_MAX_LEVEL and g.level == TycoonGame.PLAYER_LEVEL_MAX and level_events.size() == events_before and toasts.size() == toasts_before and is_equal_approx(g.repair_speed_multiplier("bench_1"), maxed_speed), "niveau : aucun toast, aucun gain ni XP accumulée après le niveau maximum (%d XP)" % g.xp)
	g.delete_save_files()
	g.free()

	var rv := TycoonGame.new()
	rv.setup(633)
	rv.start_fresh(false)
	rv.xp = TycoonGame.XP_PER_LEVEL - 10
	var rv_base_speed := rv.repair_speed_multiplier("bench_1")
	var rv_events: Array = []
	var rv_toasts: Array = []
	var rv_state := [0]
	rv.level_up.connect(func(n): rv_events.append(int(n)))
	rv.toast_requested.connect(func(text, _kind): rv_toasts.append(str(text)))
	rv.state_changed.connect(func(): rv_state[0] += 1)
	var dev_rv: Dictionary = rv.c.devices[0]
	var cust_rv := _make_test_customer("cust_level_rv", str(dev_rv.id))
	cust_rv.intake_complete = true
	rv.customers.append(cust_rv)
	rv.bench_completed["bench_1"] = {"job_id": "job_level_rv", "customer_id": "cust_level_rv", "device_id": str(dev_rv.id), "base_time": 1.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "in_progress"}
	rv._complete_checkout("bench_1", "cust_level_rv")
	var rv_level_toast := ""
	for t in rv_toasts:
		if str(t).contains("Niveau 2 atteint"):
			rv_level_toast = str(t)
	var rv_expected_xp := TycoonGame.XP_PER_LEVEL - 10 + int(round(float(dev_rv.xp)))
	check(rv.level == 2 and rv.xp == rv_expected_xp and rv_events == [2] and rv_state[0] > 0 and is_equal_approx(rv.player_level_speed_bonus(), TycoonGame.PLAYER_LEVEL_SPEED_STEP) and is_equal_approx(rv.repair_speed_multiplier("bench_1"), rv_base_speed * (1.0 + TycoonGame.PLAYER_LEVEL_SPEED_STEP)), "niveau : réparation encaissée → passage niveau 2, +%d %% vitesse et notification d'état" % step_pct)
	check(rv_level_toast.contains("+%d %% vitesse" % step_pct), "niveau : réparation encaissée → toast avec bonus (%s)" % rv_level_toast)
	rv.delete_save_files()
	rv.free()

	var off := TycoonGame.new()
	off.setup(634)
	off.start_fresh(false)
	off.xp = 90
	var off_reports: Array = []
	var off_toasts: Array = []
	off.offline_report.connect(func(text): off_reports.append(str(text)))
	off.toast_requested.connect(func(text, _kind): off_toasts.append(str(text)))
	var off_ok := off.apply_offline_progress(Time.get_unix_time_from_system() - 3600.0)
	var off_had_level_toast := false
	for t in off_toasts:
		if str(t).contains("Niveau"):
			off_had_level_toast = true
	check(off_ok and off.level >= 2 and is_equal_approx(off.player_level_speed_bonus(), float(off.level - 1) * TycoonGame.PLAYER_LEVEL_SPEED_STEP), "niveau : XP hors ligne fait monter le niveau et le bonus (niveau %d)" % off.level)
	check(not off_reports.is_empty() and str(off_reports[0]).contains("Niveau") and not off_had_level_toast, "niveau : rapport hors ligne annonce le niveau sans toast perdu au chargement (%s)" % (str(off_reports[0]) if not off_reports.is_empty() else ""))
	off.delete_save_files()
	off.free()

	var sv := TycoonGame.new()
	sv.setup(631)
	sv.start_fresh(false)
	sv.xp = 5000
	sv.level = 99
	check(sv.save_game(), "niveau : sauvegarde avec XP au-delà du plafond")
	var ld := TycoonGame.new()
	ld.setup(632)
	var load_ok := ld.load_game()
	check(load_ok and ld.xp == TycoonGame.XP_FOR_MAX_LEVEL and ld.level == TycoonGame.PLAYER_LEVEL_MAX and ld.player_level_is_maxed() and is_equal_approx(ld.repair_speed_multiplier("bench_1"), base_speed * (1.0 + TycoonGame.PLAYER_LEVEL_SPEED_MAX)), "niveau : sauvegarde au-delà du plafond rechargée bornée à %d XP et niveau %d, bonus +%d %% conservé" % [ld.xp, TycoonGame.PLAYER_LEVEL_MAX, max_pct])
	ld.delete_save_files()
	ld.free()
	sv.delete_save_files()
	sv.free()

func _test_save_load() -> void:
	print("[2] Sauvegarde / chargement")
	var save_path := TycoonGame.save_path
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(101)
	g.start_fresh(false)
	g.money = 4321.5
	g.reputation = 42.25
	g.xp = 260
	g.level = 7
	g.repairs_completed = 17
	g.clients_served = 19
	g.time_of_day = "dusk"
	g.weather_mask = 3
	g.purchased_ids["tool_screwdriver"] = true
	g.completed_trainings["training_android"] = true
	g.unlocked_rooms["storage"] = true
	g.room_items["main_workshop"]["chair"] = true
	g.bench_levels["bench_2"] = 1
	g.bench_staff["bench_2"] = ""
	g.bench_jobs["bench_2"] = null
	g.bench_completed["bench_2"] = null
	g.contracts_active["contract_start"] = {"remaining": 321.0, "progress": 7}
	g.contracts_completed["contract_tablets"] = true
	g.contracts_active["contract_tablets"] = {"remaining": 50.0, "progress": 2}
	g.purchased_ids["contract_tablets"] = true
	g.express_auto = true
	g.express_slots[0] = {"active": true, "required": 4, "progress": 2, "remaining": 80.0, "reward": 250.0, "rep": 1.5}
	g.express_slots[1] = {"active": false, "cooldown": 12.0}
	check(g.save_game(), "sauvegarde écrite")
	check(FileAccess.file_exists(save_path), "fichier de sauvegarde présent")
	check(g.save_game(), "deuxième sauvegarde (.bak créé)")
	check(FileAccess.file_exists(save_path + ".bak"), "fichier .bak présent")
	var g2 := TycoonGame.new()
	g2.setup(999)
	check(g2.load_game(), "chargement réussi")
	check(absf(g2.money - 4321.5) < 0.01, "argent restauré")
	check(absf(g2.reputation - 42.25) < 0.01, "réputation restaurée")
	check(g2.xp == 260 and g2.level == 3, "XP restaurée et niveau recalculé depuis l'XP (%d / %d)" % [g2.xp, g2.level])
	check(g2.repairs_completed == 17 and g2.clients_served == 19, "statistiques restaurées")
	check(g2.time_of_day == "dusk" and g2.weather_mask == 3, "heure et météo restaurées")
	check(g2.completed_trainings.has("training_android") and g2.purchased_ids.has("tool_screwdriver"), "achats / formations restaurés")
	check(g2.unlocked_rooms.has("storage") and g2.room_items.get("main_workshop", {}).has("chair"), "pièces et équipements restaurés")
	check(g2.bench_levels.has("bench_2") and int(g2.bench_levels["bench_2"]) == 1, "établi 2 niveau 1 restauré")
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
	check(g2.express_auto, "superviseur de commandes restauré")
	check(g2.express_slots.size() == 2 and int(g2.express_slots[0].get("progress", -1)) == 2 and int(g2.express_slots[0].get("required", 0)) == 4 and is_equal_approx(float(g2.express_slots[1].get("cooldown", 0.0)), 12.0), "commandes express restaurées (2/4, recharge 12 s)")
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	f.store_string("{ ceci n'est pas du JSON")
	f.close()
	var g3 := TycoonGame.new()
	g3.setup(5)
	check(g3.load_game(), "sauvegarde corrompue : repli sur .bak")
	check(absf(g3.money - 4321.5) < 0.01, "état restauré depuis .bak")
	var before_money := g3.money
	var before_repairs := g3.repairs_completed
	var offline_ok := g3.apply_offline_progress(Time.get_unix_time_from_system() - 3600.0)
	check(offline_ok and g3.repairs_completed > before_repairs and g3.money > before_money, "progression hors ligne appliquée (+%d réparations)" % (g3.repairs_completed - before_repairs))
	# Un fichier principal corrompu ne doit jamais écraser le .bak valide lors d'une sauvegarde.
	check(g3.save_game(), "sauvegarde acceptée après repli sur .bak")
	var g4 := TycoonGame.new()
	g4.setup(6)
	check(g4.load_game() and absf(g4.money - g3.money) < 0.01, "sauvegarde saine après repli sur .bak")
	check(not g4._read_save_file(save_path + ".bak").is_empty(), "fichier .bak préservé après repli")
	var f_struct := FileAccess.open(save_path, FileAccess.WRITE)
	f_struct.store_string("{\"godot_port\": true, \"save_version\": 1}")
	f_struct.close()
	var g5 := TycoonGame.new()
	g5.setup(7)
	check(g5.load_game() and absf(g5.money - 4321.5) < 0.01, "sauvegarde mal structurée : repli sur .bak")
	# Valeur imbriquée mal typée (room_items non tableau) : repli sur .bak au lieu d'une erreur.
	var f_nested := FileAccess.open(save_path, FileAccess.WRITE)
	f_nested.store_string("{\"godot_port\": true, \"save_version\": 1, \"money\": 10, \"reputation\": 10, \"shop_level_index\": 0, \"cash_desk_level\": 0, \"purchased_ids\": [], \"completed_trainings\": [], \"unlocked_rooms\": [], \"employees\": [], \"customers\": [], \"contracts_completed\": [], \"room_items\": {\"main_workshop\": \"oups\"}, \"bench_levels\": {}, \"bench_staff\": {}, \"bench_jobs\": {}, \"bench_completed\": {}, \"contracts_active\": {}, \"ops\": {}}")
	f_nested.close()
	var g8 := TycoonGame.new()
	g8.setup(10)
	check(g8.load_game() and absf(g8.money - 4321.5) < 0.01, "sauvegarde imbriquée mal typée : repli sur .bak")
	g8.free()
	# Niveaux de modules mal typés (room_item_levels non dictionnaire par pièce) : repli sur .bak.
	var f_lvls := FileAccess.open(save_path, FileAccess.WRITE)
	f_lvls.store_string("{\"godot_port\": true, \"save_version\": 1, \"money\": 10, \"reputation\": 10, \"shop_level_index\": 0, \"cash_desk_level\": 0, \"purchased_ids\": [], \"completed_trainings\": [], \"unlocked_rooms\": [], \"employees\": [], \"customers\": [], \"contracts_completed\": [], \"room_items\": {}, \"room_item_levels\": {\"main_workshop\": \"oups\"}, \"bench_levels\": {}, \"bench_staff\": {}, \"bench_jobs\": {}, \"bench_completed\": {}, \"contracts_active\": {}, \"ops\": {}}")
	f_lvls.close()
	var g9 := TycoonGame.new()
	g9.setup(11)
	check(g9._read_save_file(save_path).is_empty() and g9.load_game() and absf(g9.money - 4321.5) < 0.01, "sauvegarde : room_item_levels mal typé rejeté, repli sur .bak")
	g9.free()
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
	var fb := FileAccess.open(save_path + ".bak.tmp", FileAccess.WRITE)
	fb.store_string("x")
	fb.close()
	g7.delete_save_files()
	check(not FileAccess.file_exists(save_path) and not FileAccess.file_exists(save_path + ".tmp") and not FileAccess.file_exists(save_path + ".bak.tmp"), "ménage .tmp et .bak.tmp")
	g6.free()
	g7.free()
	g4.delete_save_files()
	check(not FileAccess.file_exists(save_path), "fichiers de sauvegarde nettoyés")
	g.free()
	g2.free()
	g3.free()
	g4.free()
	g5.free()

func _test_progression_and_actions() -> void:
	print("[3] Progression, achats, contrats, météo")
	var g := TycoonGame.new()
	g.setup(202)
	g.start_fresh(false)
	_clean_saves()
	check(g.add_full_money(), "outil de test : argent")
	check(g.add_full_reputation(), "outil de test : réputation")
	check(not g.unlock_room("storage"), "Réserve verrouillée avant amélioration de la boutique")
	check(g.upgrade_shop(), "amélioration boutique → Petit Atelier")
	check(g.shop_level_index == 1, "niveau de boutique = 1")
	check(not g.unlock_room("storage"), "Réserve verrouillée au niveau Petit Atelier")
	check(g.unlock_room("reception"), "l'Accueil est la première pièce à débloquer")
	check(g.unlocked_rooms.has("reception"), "Accueil débloqué")
	check(g.upgrade_shop(), "amélioration boutique → Atelier Moderne")
	check(g.unlock_room("storage"), "déblocage de la Réserve")
	check(g.unlocked_rooms.has("storage"), "Réserve débloquée")
	check(g.purchase_room_item("storage"), "achat de la première installation de la Réserve")
	check(g.room_items.get("storage", {}).has("storage_shelves"), "étagères de stockage installées")
	var benches_before := g.bench_levels.size()
	check(g.purchase_workbench(), "achat d'un nouvel établi (bench_2)")
	check(g.bench_levels.size() == benches_before + 1 and g.bench_levels.has("bench_2"), "bench_2 présent")
	check(g.hire_technician("tech_intern"), "embauche d'un technicien stagiaire")
	check(g.hired_tech_count() == 1, "1 technicien embauché")
	# La promotion conserve les gains de niveau (vitesse, qualité, salaire).
	var promo_emp: Dictionary = g.tech_employees()[0]
	for i in 5:
		g.upgrade_technician(str(promo_emp.id))
	var promo_speed_before := float(promo_emp.speed)
	var promo_quality_before := float(promo_emp.quality)
	var promo_level_before := int(promo_emp.level)
	check(g.promote_technician("tech_regular", str(promo_emp.id)), "promotion du technicien stagiaire")
	check(float(promo_emp.speed) >= promo_speed_before - 0.001 and float(promo_emp.quality) >= promo_quality_before - 0.001 and int(promo_emp.level) == promo_level_before, "promotion : gains de niveau conservés (vitesse %.2f, qualité %.2f, salaire %s)" % [float(promo_emp.speed), float(promo_emp.quality), g.fmt_money(float(promo_emp.daily_wage))])
	check(not g.bench_staff.values().has(TycoonGame.FREE_AGENT), "le gérant gratuit est remplacé par le technicien")
	check(g.upgrade_workbench("bench_1"), "amélioration de l'établi 1")
	check(g.bench_tier_index("bench_1") == 1, "établi 1 au niveau 2")
	check(g.complete_training("training_android"), "formation Android suivie")
	check(g.purchase_tool("tool_screwdriver"), "achat du tournevis")
	check(g.start_contract("contract_start"), "contrat « Premières Réparations » activé")
	for i in 15:
		g._report_contract_progress("Smartphone")
	check(g.contracts_completed.has("contract_start"), "contrat terminé après 15 réparations")
	check(not g.contracts_active.has("contract_start"), "contrat retiré des actifs")
	# Récompense d'objectif conforme à Unity (+150 €, +2 rép., cible inchangée)
	g.reputation = 100.0
	var before_obj_money := g.money
	var before_obj_rep := g.reputation
	g._complete_objective()
	check(absf(g.money - before_obj_money - 150.0) < 0.01, "missions : carte de départ → +150 €")
	check(absf(g.reputation - before_obj_rep - 20.0) < 0.01, "missions : carte de départ → +20 réputation")
	check(int(g.ops.mission_total) == 1 and int(g.local_mission_current().get("progress", -1)) == 0 and int(g.ops.objective_progress) == 0 and int(g.ops.objective_target) == int(g.local_mission_current().get("target", 0)) and not str(g.local_mission_current().get("id", "")).is_empty(), "missions : réussite de la carte de départ → carte suivante piochée, progression remise à zéro et miroir objectif aligné")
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
	g.toggle_weather(TycoonGame.WEATHER_RAIN)
	g.toggle_weather(TycoonGame.WEATHER_FOG)
	check(g.weather_mask == 3, "pluie + brouillard cumulés")
	g.toggle_weather(TycoonGame.WEATHER_RAIN)
	check(g.weather_mask == 2, "pluie désactivée, brouillard conservé")
	var emp_rows: Array = g.get_menu_rows("employees")
	check(emp_rows.size() > 5, "onglet employés riche après embauche (%d lignes)" % emp_rows.size())
	var contract_rows: Array = g.get_menu_rows("contracts")
	check(contract_rows.size() >= 2, "onglet contrats non vide")
	check(g.contract_by_id("contract_macs").req.has("training_pc"), "contrat Apple Corps : prérequis Formation PC")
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
	# Un technicien licencié libère sa réparation en cours (reprise possible par un autre établi).
	var tech_id := ""
	for emp in g.employees:
		if str(emp.role_type) == "technician":
			tech_id = str(emp.id)
			break
	var tech_emp := g.employee_by_id(tech_id)
	var tech_bench := g._assigned_bench_of(tech_id)
	g.bench_jobs[tech_bench] = {"job_id": "job_fire", "customer_id": "cust_fire", "device_id": str(g.c.devices[0].id), "base_time": 10.0, "remaining": 5.0, "price": 10.0, "quoted": 10.0, "material_cost": 0.0}
	g._fire_employee(tech_emp, "test")
	check(g.bench_jobs.get(tech_bench) == null, "technicien licencié : réparation en cours libérée")
	# Bonus téléphone du rôle caissier pris en compte.
	g.hire_cashier("cashier_starter")
	var cash_id := ""
	for emp in g.employees:
		if str(emp.role_type) == "cashier":
			cash_id = str(emp.id)
			break
	check(g.promote_cashier("cashier_regular", cash_id) and g.phone_bonus() >= 0.1, "bonus téléphone du rôle caissier appliqué")
	g.delete_save_files()
	g.free()

func _test_zone_staffing() -> void:
	print("[7b] Staffing par zone (mode Refondation)")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(606)
	g.start_fresh(false)
	var def_workshop := g.room_staff_def("main_workshop")
	check(not def_workshop.is_empty() and int(def_workshop.get("workers_required", 0)) == 1 and str(def_workshop.get("workers_type_required", "")) == "technician" and str(def_workshop.get("need_name", "")) == "Réparation", "staffing : l'Atelier principal demande 1 technicien (besoin Réparation)")
	var total_tech := 0
	var total_cash := 0
	for room in g.c.rooms:
		var def := g.room_staff_def(str(room.id))
		if def.is_empty():
			continue
		if str(def.get("workers_type_required", "")) == "technician":
			total_tech += int(def.get("workers_required", 0))
		else:
			total_cash += int(def.get("workers_required", 0))
	check(total_tech == 7 and total_cash == 3, "staffing : demande totale du jeu = 7 techniciens et 3 caissiers (%d / %d)" % [total_tech, total_cash])
	check(g.room_staff_def("break_room").is_empty() and g.room_staff_def("parking_part_1").is_empty() and g.room_staff_def("parking_part_2").is_empty(), "staffing : pause et parkings sans demande d'employés")
	check(g.staff_supplied("technician") == 1 and g.staff_required("technician") == 1 and is_equal_approx(g.staff_coverage_factor("technician"), 1.0) and str(g.staffing_room_entry("main_workshop").get("state", "")) == "complete", "staffing : au départ, le gérant couvre 1/1 technicien (Atelier principal complet)")
	var start_need := g.staffing_need_rewards()
	check(is_equal_approx(float(start_need.money), 2.0) and is_equal_approx(float(start_need.rep), 0.10) and int(start_need.needs_total) == 1 and int(start_need.complete) == 1, "staffing : récompense initiale du besoin = +2,00 € et +0,10 rép. par réparation")
	check(g.staffing_state(0, 1) == "critical" and g.staffing_state(1, 2) == "short" and g.staffing_state(0, 2) == "critical" and g.staffing_state(2, 2) == "complete" and g.staffing_state(0, 0) == "none", "staffing : seuils Complet / Partiel (≥ 50 %) / Critique (< 50 %) / Aucun besoin")
	# Accueil : besoin caissier non couvert au déblocage.
	g.unlocked_rooms["reception"] = true
	var acc := g.staffing_room_entry("reception")
	check(g.staff_required("cashier") == 1 and g.staff_supplied("cashier") == 0 and is_equal_approx(float(acc.get("factor", -1.0)), 0.0) and str(acc.get("state", "")) == "critical", "staffing : Accueil débloqué sans caissier → couverture 0/1, Critique")
	g.money = 5000.0
	check(g.hire_cashier("cashier_starter"), "staffing : caissier embauché")
	check(g.staff_supplied("cashier") == 1 and is_equal_approx(g.staff_coverage_factor("cashier"), 1.0) and str(g.staffing_room_entry("reception").get("state", "")) == "complete", "staffing : 1 caissier couvre l'Accueil (1/1, Complet)")
	var acc_need := g.staffing_need_rewards()
	check(is_equal_approx(float(acc_need.money), 3.5) and is_equal_approx(float(acc_need.rep), 0.20) and int(acc_need.needs_total) == 2, "staffing : besoins Atelier + Accueil = +3,50 € et +0,20 rép.")
	# Réserve : 2e technicien demandé → couverture mutualisée 1/2 = 50 % (Partiel).
	g.unlocked_rooms["storage"] = true
	var sig_short := g.staffing_room_signature("storage")
	var stor := g.staffing_room_entry("storage")
	check(g.staff_required("technician") == 2 and g.staff_supplied("technician") == 1 and is_equal_approx(float(stor.get("factor", -1.0)), 0.5) and int(stor.get("percent", 0)) == 50 and str(stor.get("state", "")) == "short", "staffing : Réserve débloquée → techniciens 1/2 (50 %), Partiel")
	check(is_equal_approx(float(stor.get("current_money", 0.0)), 1.25) and is_equal_approx(float(stor.get("reward_money", 0.0)), 2.5), "staffing : besoin Pièces détachées réduit de 2,50 € à 1,25 € à 50 %")
	check(g.hire_technician("tech_intern"), "staffing : technicien embauché")
	var stor_done := g.staffing_room_entry("storage")
	var sig_done := g.staffing_room_signature("storage")
	check(g.staff_supplied("technician") == 2 and g.staff_required("technician") == 2 and str(stor_done.get("state", "")) == "complete" and int(stor_done.get("percent", 0)) == 100 and sig_done != sig_short, "staffing : 1 technicien embauché → 2/2 techniciens (100 %), Complet, signature du panneau modifiée")
	var done_need := g.staffing_need_rewards()
	check(is_equal_approx(float(done_need.money), 6.0) and is_equal_approx(float(done_need.rep), 0.20) and int(done_need.complete) == 3, "staffing : besoins couverts = +6,00 € et +0,20 rép. (Atelier 2 + Accueil 1,5 + Réserve 2,5)")
	var tech_sum := g.staff_type_summary("technician")
	check(int(tech_sum.hired) == 2 and int(tech_sum.required) == 2 and int(tech_sum.owner_included) == 1 and int(tech_sum.needs_covered) == 2 and int(tech_sum.needs_total) == 2, "staffing : résumé techniciens 2/2 (gérant inclus), 2 zones sur 2 couvertes")
	# Effet sur la recette d'une réparation : l'argent du besoin s'ajoute au paiement, la réputation à part.
	var dev: Dictionary = g.c.devices[0]
	var paid := [0.0, 0.0]
	g.repair_paid.connect(func(_b, p, r, _x, _cn, _dn):
		paid[0] = p
		paid[1] = r)
	var cust := _make_test_customer("cust_staff_test", str(dev.id))
	cust.intake_complete = true
	g.customers.append(cust)
	var money_before := g.money
	var rep_before := g.reputation
	var need_before := g.staffing_need_rewards()
	g.bench_completed["bench_1"] = {"job_id": "job_staff_test", "customer_id": "cust_staff_test", "device_id": str(dev.id), "base_time": 1.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.01, "state": "in_progress"}
	g._complete_checkout("bench_1", "cust_staff_test")
	var expected_payout := 99.99 + float(need_before.money)
	check(absf((g.money - money_before) - expected_payout) < 0.01 and absf(paid[0] - expected_payout) < 0.01, "staffing : checkout → recette %.2f € + %.2f € de besoins = %.2f €" % [99.99, float(need_before.money), expected_payout])
	check(float(paid[1]) > 0.0 and absf((g.reputation - rep_before) - (paid[1] + float(need_before.rep))) < 0.001 and not is_equal_approx(float(paid[1]), (g.reputation - rep_before)), "staffing : checkout → réputation de base inchangée dans repair_paid, bonus de besoin (+%.2f) ajouté à part" % float(need_before.rep))
	# Aller-retour sauvegarde : la couverture est recalculée depuis les pièces et les employés.
	check(g.save_game(), "staffing : sauvegarde écrite")
	var g_sl := TycoonGame.new()
	g_sl.setup(607)
	check(g_sl.load_game(), "staffing : sauvegarde relue")
	check(g_sl.staff_supplied("technician") == 2 and g_sl.staff_required("technician") == 2 and g_sl.staff_required("cashier") == 1 and is_equal_approx(float(g_sl.staffing_need_rewards().money), float(done_need.money)), "staffing : couverture recalculée après chargement (aucun champ de sauvegarde supplémentaire)")
	g_sl.free()
	# Pièce sans besoin puis licenciement : la couverture et les récompenses redescendent.
	g.unlocked_rooms["break_room"] = true
	check(g.staffing_room_entry("break_room").is_empty() and int(g.staffing_need_rewards().needs_total) == 3, "staffing : pièce sans besoin (Salle de pause) → aucune demande ni récompense")
	g.unlocked_rooms.erase("break_room")
	check(g.fire_employee(str(g.cashier_employees()[0].id)), "staffing : caissier licencié")
	var after_fire := g.staffing_need_rewards()
	check(g.staff_supplied("cashier") == 0 and str(g.staffing_room_entry("reception").get("state", "")) == "critical" and is_equal_approx(float(after_fire.money), 4.5) and is_equal_approx(float(after_fire.rep), 0.10), "staffing : licenciement → Accueil Critique (0/1), besoins réduits à 4,50 € et 0,10 rép.")
	g.delete_save_files()
	g.free()
	# Hors ligne : le bonus des besoins suit la même couverture.
	var go := TycoonGame.new()
	go.setup(608)
	go.start_fresh(false)
	go.contracts_active.clear()
	for i in go.express_slots.size():
		go.express_slots[i] = {"active": false, "cooldown": 9999.0}
	var go_money := go.money
	var go_rep := go.reputation
	var go_need := go.staffing_need_rewards()
	var off_ok := go.apply_offline_progress(Time.get_unix_time_from_system() - 3600.0)
	var off_repairs := int(go.last_offline_summary.get("repairs", 0))
	var off_expected_money := float(off_repairs) * (35.0 + float(go_need.money))
	var off_expected_rep := float(off_repairs) * (0.8 + float(go_need.rep))
	check(off_ok and off_repairs > 0 and absf((go.money - go_money) - off_expected_money) < 0.01 and absf((go.reputation - go_rep) - off_expected_rep) < 0.001, "staffing : hors ligne → %d réparations, bonus de besoin +%.2f €/rép. inclus (argent +%.2f € / attendu %.2f €, rép. +%.2f / attendu %.2f, besoin %.3f)" % [off_repairs, float(go_need.money), go.money - go_money, off_expected_money, go.reputation - go_rep, off_expected_rep, float(go_need.rep)])
	go.free()

func _test_renovation_plan() -> void:
	print("[7c] Plan de rénovation (données, complétion, bonus)")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(707)
	g.start_fresh(false)
	var plan := g.renovation_plan()
	var milestones: Array = plan.get("milestones", [])
	var phases: Array = plan.get("shop_tasks", [])
	check(milestones.size() == 4 and int(milestones[0].percent) == 25 and int(milestones[1].percent) == 50 and int(milestones[2].percent) == 75 and int(milestones[3].percent) == 100, "rénovation : 4 paliers globaux (25 / 50 / 75 / 100 %)")
	check(str(milestones[0].bonus_text).contains("vitesse") and str(milestones[1].bonus_text).contains("satisfaction") and str(milestones[2].bonus_text).contains("patience") and str(milestones[3].bonus_text).contains("recette nette"), "rénovation : bonus des paliers = vitesse, satisfaction, patience, recette nette des réparations")
	check(phases.size() == 7 and phases[0].tasks.size() == 3 and str(phases[0].title).contains("Garage") and str(phases[6].title).contains("Siège Social"), "rénovation : 7 niveaux de boutique avec 3 objectifs chacun")
	var main_room := g.renovation_room_summary("main_workshop")
	check(int(main_room.total) == 9 and int(main_room.done) == 3 and int(main_room.percent) == 33, "rénovation : Atelier principal = 9 tâches (ouvrir, 7 équipements, personnel), 3 faites (33 %) au départ")
	var delivery_tasks := g.renovation_room_tasks("delivery_zone")
	var parking_tasks := g.renovation_room_tasks("parking_part_1")
	check(delivery_tasks.size() == 2 and str(delivery_tasks[1].id) == "staff" and str(delivery_tasks[1].get("hint", "")) == "Ouvrir la pièce d'abord" and parking_tasks.size() == 1, "rénovation : Zone de livraison = ouvrir + logistique (indice pièce à ouvrir) ; parking = ouvrir seulement")
	var progress := g.renovation_progress()
	var summary := g.renovation_plan_summary()
	check(int(progress.done) == 4 and int(progress.total) == 71 and int(progress.percent) == 5, "rénovation : complétion initiale 4 / 71 tâches (5 %)")
	check(int(summary.rooms_total) == 50 and int(summary.shop_total) == 21 and int(summary.unlocked_milestones) == 0 and int(summary.next_milestone.percent) == 25, "rénovation : 50 tâches de pièces + 21 objectifs de niveau ; premier palier à 25 %")
	check(is_equal_approx(g.renovation_bonus("speed"), 0.0) and is_equal_approx(g.renovation_bonus("payout"), 0.0) and is_equal_approx(g.total_satisfaction_bonus(), g._room_bonus("satisfaction")) and is_equal_approx(g.total_patience_bonus(), g._room_bonus("patience")), "rénovation : aucun bonus actif au départ")
	var phase0 := g.renovation_phase_summary(0)
	var phase1 := g.renovation_phase_summary(1)
	check(int(phase0.total) == 12 and phase0.rooms.size() == 1 and str(phase0.rooms[0].room_id) == "main_workshop" and str(phase1.rooms[0].room_id) == "reception" and phase1.rooms.size() == 2, "rénovation : niveau 1 = Atelier principal (12 tâches) ; niveau 2 = Accueil + Parking 1")
	var level_total := 0
	for i in g.c.shop_levels.size():
		level_total += int(g.renovation_phase_summary(i).get("total", 0))
	check(level_total == 71, "rénovation : somme des niveaux = 71 tâches, sans doublon (%d)" % level_total)
	# Dépassement du palier 25 % : équiper l'Atelier, ouvrir et équiper l'Accueil, passer au Petit Atelier, embaucher un caissier.
	for item in g.room_build_items("main_workshop"):
		g.room_items["main_workshop"][str(item.id)] = true
	g.unlocked_rooms["reception"] = true
	if not g.room_items.has("reception"):
		g.room_items["reception"] = {}
	for item in g.room_build_items("reception"):
		g.room_items["reception"][str(item.id)] = true
	g.money = 100000.0
	g.reputation = 10.0
	check(g.upgrade_shop(), "rénovation : passage au Petit Atelier pour le test du palier 25 %")
	var before_cross := g.renovation_progress()
	var speed_before_cross := g.total_speed_bonus()
	var mult_before_cross := g.repair_speed_multiplier("bench_1")
	check(g.hire_cashier("cashier_starter"), "rénovation : caissier embauché pour couvrir l'Accueil")
	var after_cross := g.renovation_progress()
	var mult_after_cross := g.repair_speed_multiplier("bench_1")
	check(int(before_cross.done) == 16 and int(before_cross.percent) == 22 and int(after_cross.done) == 18 and int(after_cross.percent) == 25, "rénovation : 16/71 (22 %) avant le caissier, 18/71 (25 %) après")
	check(is_equal_approx(g.renovation_bonus("speed"), 0.05) and is_equal_approx(g.total_speed_bonus() - speed_before_cross, 0.05), "rénovation : palier 25 % débloque +5 % de vitesse de réparation")
	var ratio_expected := (1.0 + speed_before_cross + 0.05) / (1.0 + speed_before_cross)
	check(absf(mult_after_cross - mult_before_cross * ratio_expected) < 0.001, "rénovation : vitesse réelle de l'établi 1 ×%.3f après le palier 25 %% (avant ×%.3f)" % [mult_after_cross, mult_before_cross])
	var next_m := g.renovation_next_milestone()
	check(not next_m.is_empty() and int(next_m.percent) == 50 and str(next_m.name) == "Accueil soigné", "rénovation : après 25 %, prochain palier = 50 % (Accueil soigné)")
	# État complet : toutes les pièces, équipements, personnel et objectifs de niveau.
	g.unlocked_rooms.clear()
	g.room_items.clear()
	for room in g.c.rooms:
		var rid := str(room.id)
		g.unlocked_rooms[rid] = true
		g.room_items[rid] = {}
		for item in g.room_build_items(rid):
			g.room_items[rid][str(item.id)] = true
	g.employees.clear()
	for i in 6:
		g.employees.append(g._create_employee(g.c.tech_roles[0], "technician"))
	for i in 3:
		g.employees.append(g._create_employee(g.c.cashier_roles[0], "cashier"))
	g.shop_level_index = 6
	g.repairs_completed = 15
	g.reputation = 2000.0
	g.completed_trainings["training_diagnostic"] = true
	g.contracts_completed = {"contract_start": true, "contract_tablets": true, "contract_gamers": true, "contract_business_pcs": true}
	g.cash_desk_level = 1
	g.bench_levels.clear()
	for slot in g.c.bench_slots:
		g.bench_levels[str(slot.id)] = 0
	g.ensure_all_techs_assigned()
	var full_summary := g.renovation_plan_summary()
	check(int(full_summary.done) == 71 and int(full_summary.total) == 71 and int(full_summary.percent) == 100 and int(full_summary.unlocked_milestones) == 4, "rénovation : état complet = 71/71 tâches (100 %), 4 paliers débloqués")
	check(is_equal_approx(g.renovation_bonus("speed"), 0.05) and is_equal_approx(g.renovation_bonus("satisfaction"), 0.05) and is_equal_approx(g.renovation_bonus("patience"), 5.0) and is_equal_approx(g.renovation_bonus("payout"), 0.10), "rénovation : bonus cumulés à 100 % = vitesse +5 %, satisfaction +5 %, patience +5 s, revenus +10 %")
	check(is_equal_approx(g.total_satisfaction_bonus(), g._room_bonus("satisfaction") + 0.05) and is_equal_approx(g.total_patience_bonus(), g._room_bonus("patience") + 5.0), "rénovation : bonus satisfaction et patience ajoutés aux bonus d'équipement")
	var dev: Dictionary = g.c.devices[0]
	# Effet réel du palier 50 % : la satisfaction +5 % entre dans la note de l'avis.
	g._report_repair_operations(dev, 1.0, 0.5, str(dev.id))
	var qf_test := g.quality_factor(1.0)
	var expected_rating := clampf(TycoonGame.RATING_BASE + TycoonGame.RATING_QUALITY_WEIGHT * qf_test + TycoonGame.RATING_PATIENCE_WEIGHT * clampf(0.5 + g.total_satisfaction_bonus(), 0.0, 1.0), 1.0, 5.0)
	var rating_without := clampf(TycoonGame.RATING_BASE + TycoonGame.RATING_QUALITY_WEIGHT * qf_test + TycoonGame.RATING_PATIENCE_WEIGHT * clampf(0.5 + g._room_bonus("satisfaction"), 0.0, 1.0), 1.0, 5.0)
	var got_rating := float(g.ops.review_history[0].get("rating", 0.0))
	check(absf(got_rating - expected_rating) < 0.001 and expected_rating > rating_without + 0.01, "rénovation : avis client à 100 %% → note %.2f (satisfaction +5 %% appliquée, %.2f sans bonus)" % [got_rating, rating_without])
	# Effet réel du palier 75 % : la patience +5 s entre dans la patience du client créé.
	g.rng.seed = 707
	var spawn_ok := g.try_spawn_customer(true, true)
	var spawn_cust: Dictionary = g.customers[g.customers.size() - 1] if spawn_ok else {}
	var seg_pat := maxf(0.5, float(spawn_cust.get("patience_mult", 1.0)))
	var patience_base := float(spawn_cust.get("max_patience", 0.0)) / seg_pat
	check(spawn_ok and patience_base >= 45.0 + g.total_patience_bonus() - 0.001 and patience_base <= 90.0 + g.total_patience_bonus() + 0.001, "rénovation : patience du client créé dans [%.1f ; %.1f] s (bonus total +%.1f s dont rénovation +%.1f s)" % [45.0 + g.total_patience_bonus(), 90.0 + g.total_patience_bonus(), g.total_patience_bonus(), g.renovation_bonus("patience")])
	if spawn_ok:
		g._remove_customer_internal(str(spawn_cust.id), "served")
	# Paiement d'une réparation à 100 % : revenus +10 % puis besoins des zones.
	var paid := [0.0, 0.0]
	g.repair_paid.connect(func(_b, p, r, _x, _cn, _dn):
		paid[0] = p
		paid[1] = r)
	var cust := _make_test_customer("cust_reno_full", str(dev.id))
	cust.intake_complete = true
	g.customers.append(cust)
	var money_before := g.money
	var need_before := g.staffing_need_rewards()
	g.bench_completed["bench_1"] = {"job_id": "job_reno_full", "customer_id": "cust_reno_full", "device_id": str(dev.id), "base_time": 1.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.01, "state": "in_progress"}
	g._complete_checkout("bench_1", "cust_reno_full")
	var expected_payout := 99.99 * 1.10 + float(need_before.money)
	check(absf((g.money - money_before) - expected_payout) < 0.01 and absf(paid[0] - expected_payout) < 0.01, "rénovation : checkout à 100 %% → 99,99 € ×1,10 + besoins (%.2f €) = %.2f €" % [float(need_before.money), expected_payout])
	# Rapport hors ligne à 100 % : base ×1,10, besoins des zones comptés en extra_money.
	g.contracts_active.clear()
	for i in g.express_slots.size():
		g.express_slots[i] = {"active": false, "cooldown": 9999.0}
	var off_ok := g.apply_offline_progress(Time.get_unix_time_from_system() - 35.0)
	var off_repairs := int(g.last_offline_summary.get("repairs", 0))
	var need_off := g.staffing_need_rewards()
	var expected_base_off := float(off_repairs) * 35.0 * 1.10
	var expected_extra_off := float(need_off.money) * float(off_repairs)
	check(off_ok and off_repairs > 0 and absf(float(g.last_offline_summary.money) - (expected_base_off + expected_extra_off)) < 0.01 and absf(float(g.last_offline_summary.extra_money) - expected_extra_off) < 0.01, "rénovation : hors ligne à 100 %% → base ×1,10 (%.2f €) + besoins (%.2f €) = %.2f €" % [expected_base_off, expected_extra_off, expected_base_off + expected_extra_off])
	# Sauvegarde : aucun champ rénovation écrit, complétion et bonus recalculés au chargement.
	check(g.save_game(), "rénovation : sauvegarde écrite")
	var raw_save := FileAccess.get_file_as_string(TycoonGame.save_path)
	check(not raw_save.contains("\"renovation\""), "rénovation : aucun champ de sauvegarde supplémentaire")
	var g_sl := TycoonGame.new()
	g_sl.setup(708)
	check(g_sl.load_game(), "rénovation : sauvegarde relue")
	check(int(g_sl.renovation_progress().percent) == 100 and is_equal_approx(g_sl.renovation_bonus("payout"), 0.10), "rénovation : complétion 100 % et bonus recalculés après chargement")
	var has_reno_section := false
	var has_reno_phase := false
	for row in g_sl.get_menu_rows("shop"):
		if str(row.get("type", "")) == "section" and str(row.get("title", "")) == "PLAN DE RÉNOVATION":
			has_reno_section = true
		if str(row.get("title", "")).contains("Siège Social") and str(row.get("subtitle", "")).contains("terminé"):
			has_reno_phase = true
	check(has_reno_section and has_reno_phase, "rénovation : l'onglet BOUTIQUE expose le plan global, les paliers, les niveaux et les pièces")
	g_sl.free()
	g.delete_save_files()
	g.free()

func _test_reception_needs() -> void:
	print("[7d] Besoins des clients en attente (Accueil, patience, satisfaction)")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(709)
	g.start_fresh(false)
	var needs: Array = g.reception_needs()
	var expected_map := {"welcome": "reception_counter", "seat": "reception_seats", "fast": "reception_register", "ambiance": "reception_decor"}
	var map_ok := needs.size() == 4
	for n in needs:
		if str(expected_map.get(str(n.get("id", "")), "")) != str(n.get("equipment", "")) or str(n.get("equipment_name", "")) == "" or str(n.get("desc", "")) == "":
			map_ok = false
	check(map_ok, "besoins d'accueil : 4 besoins (Accueil, Confort, Rapidité, Ambiance) reliés aux 4 équipements de l'Accueil")
	var rules := g.reception_need_rules()
	check(is_equal_approx(float(rules.patience_mult_satisfied), 0.75) and is_equal_approx(float(rules.patience_mult_unmet), 1.15) and is_equal_approx(float(rules.satisfaction_bonus), 0.08) and is_equal_approx(float(rules.satisfaction_penalty), 0.05), "besoins d'accueil : règles = patience ×0,75 et satisfaction +8 % si satisfait, ×1,15 et −5 % sinon")
	var dev: Dictionary = g.c.devices[0]
	# Sans Accueil ouvert : formules existantes inchangées.
	var base_cust := _make_test_customer("cust_need_base", str(dev.id))
	base_cust.need_id = "seat"
	base_cust.patience = 30.0
	base_cust.max_patience = 60.0
	g.customers.append(base_cust)
	check(not bool(g.reception_need_summary().active) and is_equal_approx(g.customer_need_patience_mult(base_cust), 1.0), "besoins d'accueil : inactifs tant que l'Accueil n'est pas ouvert")
	g._tick_customers(1.0)
	check(is_equal_approx(float(base_cust.patience), 29.0) and is_equal_approx(float(base_cust.satisfaction), 29.0 / 60.0), "besoins d'accueil : sans Accueil, patience −1 s/s et satisfaction = patience / patience max")
	g.customers.clear()
	# Accueil ouvert, aucun équipement : besoin non satisfait.
	g.unlocked_rooms["reception"] = true
	g.room_items["reception"] = {}
	var unmet := _make_test_customer("cust_need_seat", str(dev.id))
	unmet.need_id = "seat"
	unmet.patience = 30.0
	unmet.max_patience = 60.0
	g.customers.append(unmet)
	var sum_unmet := g.reception_need_summary()
	check(bool(sum_unmet.active) and int(sum_unmet.waiting) == 1 and int(sum_unmet.satisfied) == 0 and int(sum_unmet.owned_count) == 0, "besoins d'accueil : Accueil ouvert sans équipement → 0 / 1 besoin satisfait")
	check(not g.customer_need_satisfied(unmet) and is_equal_approx(g.customer_need_patience_mult(unmet), 1.15), "besoins d'accueil : besoin Confort non satisfait → patience ×1,15")
	g._tick_customers(1.0)
	var expected_unmet_patience := 30.0 - 1.15
	var expected_unmet_sat := expected_unmet_patience / 60.0 - 0.05
	check(is_equal_approx(float(unmet.patience), expected_unmet_patience) and is_equal_approx(float(unmet.satisfaction), expected_unmet_sat), "besoins d'accueil : client non satisfait → patience %.2f s, satisfaction %.3f" % [float(unmet.patience), float(unmet.satisfaction)])
	# Achat réel de la Zone d'attente via l'API, puis tick réel : besoin Confort satisfait.
	g.room_items["reception"] = {"reception_counter": true}
	g.money = 10000.0
	var money_before_seats := g.money
	check(g.purchase_room_item("reception") and g.room_items["reception"].has("reception_seats") and absf((money_before_seats - g.money) - 650.0) < 0.01, "besoins d'accueil : achat réel de la Zone d'attente via purchase_room_item (650 €)")
	var sum_ok := g.reception_need_summary()
	check(bool(sum_ok.active) and int(sum_ok.satisfied) == 1 and int(sum_ok.waiting) == 1 and int(sum_ok.owned_count) == 2 and g.customer_need_satisfied(unmet), "besoins d'accueil : Zone d'attente installée → besoin Confort satisfait, 1 / 1 client satisfait")
	g.spawn_timer = 1000000000.0
	g.phone_timer = 1000000000.0
	g.arrival_cooldown = 0.0
	g.tick(1.0)
	var expected_ok_patience := expected_unmet_patience - 0.75
	var expected_ok_sat := expected_ok_patience / 60.0 + 0.08
	check(is_equal_approx(float(unmet.patience), expected_ok_patience) and is_equal_approx(float(unmet.satisfaction), expected_ok_sat), "besoins d'accueil : tick réel après achat → patience %.2f s, satisfaction %.3f" % [float(unmet.patience), float(unmet.satisfaction)])
	# La satisfaction d'attente entre dans l'avis existant au checkout.
	var waiting_sat := float(unmet.satisfaction)
	unmet.intake_complete = true
	var expected_review_rating := clampf(TycoonGame.RATING_BASE + TycoonGame.RATING_QUALITY_WEIGHT * g.quality_factor(g.repair_quality_modifier("bench_1")) + TycoonGame.RATING_PATIENCE_WEIGHT * clampf(waiting_sat + g.total_satisfaction_bonus(), 0.0, 1.0), 1.0, 5.0)
	g.bench_completed["bench_1"] = {"job_id": "job_need_review", "customer_id": "cust_need_seat", "device_id": str(dev.id), "base_time": 1.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "in_progress"}
	g._complete_checkout("bench_1", "cust_need_seat")
	var got_review_rating := float(g.ops.review_history[0].get("rating", 0.0))
	check(absf(got_review_rating - expected_review_rating) < 0.001, "besoins d'accueil : la satisfaction d'attente entre dans la note de l'avis (%.2f / attendu %.2f)" % [got_review_rating, expected_review_rating])
	# Chaque équipement ne satisfait que son besoin.
	var all_ok := true
	for n in needs:
		var nid := str(n.id)
		g.room_items["reception"] = {}
		var probe := _make_test_customer("cust_need_probe_" + nid, str(dev.id))
		probe.need_id = nid
		for other in needs:
			var equipped := str(other.equipment)
			g.room_items["reception"][equipped] = true
			var should := str(other.id) == nid
			if g.customer_need_satisfied(probe) != should:
				all_ok = false
			g.room_items["reception"].erase(equipped)
	check(all_ok, "besoins d'accueil : chaque équipement ne satisfait que le besoin correspondant")
	# Spawn : un besoin valide par client, affecté en boucle ; sauvegarde et ancienne sauvegarde.
	g.customers.clear()
	g.room_items["reception"] = {"reception_seats": true}
	var spawn_ok := true
	var seen_needs: Dictionary = {}
	for i in 4:
		var before_n := g.customers.size()
		if not g.try_spawn_customer(true, true) or g.customers.size() != before_n + 1:
			spawn_ok = false
			continue
		var cnew: Dictionary = g.customers[g.customers.size() - 1]
		cnew["arrived"] = true
		cnew["arrival_timer"] = 0.0
		var nid := str(cnew.get("need_id", ""))
		if g.reception_need_def(nid).is_empty():
			spawn_ok = false
		seen_needs[nid] = true
	check(spawn_ok and seen_needs.size() == needs.size(), "besoins d'accueil : chaque client créé reçoit un besoin valide, les 4 besoins tournent (%d)" % seen_needs.size())
	var sum_spawn := g.reception_need_summary()
	check(int(sum_spawn.waiting) == 4 and int(sum_spawn.satisfied) == 1 and int(sum_spawn.unmet) == 3 and int(sum_spawn.waiting_by_need.get("seat", 0)) == 1, "besoins d'accueil : 4 clients en attente, 1 satisfait avec la seule Zone d'attente")
	var saved_need := str(g.customers[0].get("need_id", ""))
	check(g.save_game(), "besoins d'accueil : sauvegarde écrite")
	var raw_save := FileAccess.get_file_as_string(TycoonGame.save_path)
	var parsed_save = JSON.parse_string(raw_save)
	check(parsed_save is Dictionary and int((parsed_save as Dictionary).get("save_version", 0)) == TycoonGame.SAVE_VERSION and raw_save.contains("\"need_id\""), "besoins d'accueil : besoin enregistré par client, version de sauvegarde inchangée (%d)" % TycoonGame.SAVE_VERSION)
	var data_old: Dictionary = g._read_save_file(TycoonGame.save_path)
	var old_customers: Array = data_old.get("customers", [])
	for idx in old_customers.size():
		var item: Dictionary = old_customers[idx]
		if idx % 2 == 0:
			item.erase("need_id")
		else:
			item["need_id"] = 42
	var old_fw := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	old_fw.store_string(JSON.stringify(data_old))
	old_fw.close()
	var g_old := TycoonGame.new()
	g_old.setup(710)
	var old_ok := g_old.load_game()
	var old_needs_ok := old_ok and g_old.customers.size() == 4
	if old_needs_ok:
		for cust_old in g_old.customers:
			if typeof(cust_old.get("need_id")) != TYPE_STRING or g_old.reception_need_def(str(cust_old.get("need_id", ""))).is_empty():
				old_needs_ok = false
	if old_needs_ok:
		var legacy_cust: Dictionary = g_old.customers[0]
		var legacy_patience := float(legacy_cust.patience)
		g_old._tick_customers(1.0)
		var legacy_waiting := g_old.customer_is_waiting(legacy_cust) and float(legacy_cust.patience) < legacy_patience
		var legacy_reviews := int(g_old.ops.get("reviews_received", 0))
		g_old.bench_completed["bench_1"] = {"job_id": "job_legacy_need", "customer_id": str(legacy_cust.id), "device_id": str(dev.id), "base_time": 1.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "in_progress"}
		g_old._complete_checkout("bench_1", str(legacy_cust.id))
		old_needs_ok = legacy_waiting and g_old.customers.size() == 3 and int(g_old.ops.get("reviews_received", 0)) == legacy_reviews + 1
	check(old_needs_ok, "besoins d'accueil : ancienne sauvegarde sans/mal typée need_id → repli valide, attente et checkout fonctionnels")
	g_old.free()
	check(g.save_game(), "besoins d'accueil : sauvegarde avec besoin")
	var g_sl := TycoonGame.new()
	g_sl.setup(711)
	var sl_ok := g_sl.load_game()
	var sl_sum := g_sl.reception_need_summary() if sl_ok else {}
	check(sl_ok and g_sl.customers.size() == 4 and str(g_sl.customers[0].get("need_id", "")) == saved_need and int(sl_sum.get("waiting", 0)) == 4 and int(sl_sum.get("satisfied", 0)) == 1, "besoins d'accueil : besoins et satisfaction 1 / 4 restaurés après chargement")
	g_sl.free()
	g.delete_save_files()
	g.free()

func _test_express_orders() -> void:
	print("[3b] Commandes express (inspiration Lumber Inc / Prison Empire)")
	var g := TycoonGame.new()
	g.setup(303)
	g.start_fresh(false)
	_clean_saves()
	check(g.express_slots.size() == TycoonGame.EXPRESS_SLOT_COUNT and bool(g.express_slots[0].get("active", false)), "commande express active sur l'emplacement 1")
	check(not g._express_slot_unlocked(1), "emplacement 2 verrouillé sans la pièce Bureau")
	var has_express := false
	for row in g.get_menu_rows("contracts"):
		if str(row.get("key", "")).begins_with("express_"):
			has_express = true
	check(has_express, "commandes express affichées dans l'onglet Contrats")
	var required := int(g.express_slots[0].required)
	var money_before := g.money
	var rep_before := g.reputation
	for i in required:
		g._report_express_progress()
	check(g.money > money_before and g.reputation > rep_before, "commande express livrée : récompense versée")
	check(not bool(g.express_slots[0].get("active", true)) and float(g.express_slots[0].get("cooldown", 0.0)) > 0.0, "emplacement 1 en recharge après livraison")
	g._tick_express(TycoonGame.EXPRESS_COOLDOWN + 0.5)
	check(bool(g.express_slots[0].get("active", false)), "nouvelle commande générée après la recharge")
	check(not g.purchase_express_supervisor(), "superviseur refusé sans la pièce Bureau")
	g.unlocked_rooms["office"] = true
	g.add_full_money()
	var before_sup := g.money
	g.express_slots[0] = {"active": false, "cooldown": 10.0}
	check(g.purchase_express_supervisor() and g.express_auto, "superviseur de commandes embauché avec le Bureau")
	check(absf(before_sup - g.money - TycoonGame.EXPRESS_SUPERVISOR_COST) < 0.01, "coût du superviseur débité (5 000 €)")
	check(bool(g.express_slots[0].get("active", false)), "superviseur : relance immédiate de l'emplacement en recharge")
	g._tick_express(0.1)
	check(bool(g.express_slots[1].get("active", false)), "emplacement 2 activé après déblocage du Bureau")
	g.express_slots[0] = {"active": true, "required": 3, "progress": 0, "remaining": 100.0, "reward": 200.0, "rep": 1.0}
	g.express_slots[1] = {"active": false, "cooldown": 10.0}
	var before_auto := g.money
	for i in 3:
		g._report_express_progress()
	check(is_equal_approx(g.money - before_auto, 220.0), "commande livrée avec superviseur : récompense +10 % (200 → 220 €)")
	check(bool(g.express_slots[0].get("active", false)), "superviseur : relance immédiate d'une commande")
	g.express_auto = false
	g.express_slots[1] = {"active": true, "required": 3, "progress": 0, "remaining": 1.0, "reward": 200.0, "rep": 1.0}
	g._tick_express(2.0)
	check(not bool(g.express_slots[1].get("active", true)) and is_equal_approx(float(g.express_slots[1].get("cooldown", 0.0)), TycoonGame.EXPRESS_COOLDOWN), "commande expirée : emplacement en recharge")
	g.shop_level_index = 6
	var max_req := 0
	for i in 200:
		var order := g._new_express_order()
		max_req = maxi(max_req, int(order.required))
	check(max_req == 10, "commande express : besoin maximal de 10 atteignable")

func _test_audit_regressions() -> void:
	print("[3c] Garde-fous d'audit (caisse, hors ligne, express)")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(77)
	g.start_fresh(false)
	check(not g.apply_offline_progress(Time.get_unix_time_from_system() - 20.0), "hors ligne : 20 s ignorées")
	var g_off := TycoonGame.new()
	g_off.setup(31)
	g_off.start_fresh(false)
	check(g_off.apply_offline_progress(Time.get_unix_time_from_system() - 45.0) and int(g_off.ops.offline.repairs) >= 1, "hors ligne : 45 s donnent au moins 1 réparation")
	g_off.free()
	var g_cap := TycoonGame.new()
	g_cap.setup(32)
	g_cap.start_fresh(false)
	check(g_cap.apply_offline_progress(Time.get_unix_time_from_system() - 36000.0) and int(g_cap.ops.offline.repairs) == 120, "hors ligne : plafond de 120 réparations")
	g_cap.free()
	# Établi en attente de caisse : pas de nouvelle réparation (pas d'écrasement du job terminé).
	g.add_full_money()
	g.hire_cashier("cashier_starter")
	g.customers.clear()
	var dev_id := str(g.c.devices[0].id)
	var cust_a := {"id": "cust_a", "name": "A", "arrived": true, "is_in_intake": false, "intake_complete": true, "checkout_pending": false, "device_ids": [dev_id], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0, "budget": 1.0, "rep_mult": 1.0, "patience_mult": 1.0}
	g.customers.append(cust_a)
	g.bench_jobs["bench_1"] = {"job_id": "job_g1", "customer_id": "cust_a", "device_id": dev_id, "base_time": 10.0, "remaining": 0.5, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "in_progress"}
	g._complete_repair("bench_1")
	g.customers.append({"id": "cust_b", "name": "B", "arrived": true, "is_in_intake": false, "intake_complete": true, "checkout_pending": false, "device_ids": [dev_id], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0, "budget": 1.0, "rep_mult": 1.0, "patience_mult": 1.0})
	check(not g._try_auto_assign("bench_1") and g.bench_completed.get("bench_1") != null and g.bench_jobs.get("bench_1") == null, "établi en attente de caisse : pas de nouvelle réparation")
	# Commandes express : besoin, progression et récompense plafonnés au chargement.
	var clamped: Dictionary = g._load_express_slot({"active": true, "required": 999, "progress": 999, "remaining": 100.0, "reward": 999999.0, "rep": 999.0})
	check(int(clamped.required) == TycoonGame.EXPRESS_MAX_REQUIRED and int(clamped.progress) <= int(clamped.required) and float(clamped.reward) <= 5000.0 and float(clamped.rep) <= 100.0, "commande express chargée : besoin, progression et récompense plafonnés")
	g.delete_save_files()
	g.free()

func _test_tycoon_meta() -> void:
	print("[3d] Cadeau quotidien, boost et bonus de retour")
	TycoonGame.save_path = "user://savegame_test.json"
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(88)
	g.start_fresh(false)
	check(g.daily_available(1000) and g.daily_upcoming_day(1000) == 1 and g.daily_claimed_days(1000) == 0, "cadeau du jour : disponible au jour 1")
	var m0 := g.money
	var r0 := g.reputation
	var reward1: Dictionary = g.daily_reward_for_day(1)
	check(g.claim_daily_reward(1000) and is_equal_approx(g.money, m0 + float(reward1.money)) and is_equal_approx(g.reputation, r0 + float(reward1.rep)), "cadeau du jour 1 : argent et réputation crédités")
	check(not g.daily_available(1000) and not g.claim_daily_reward(1000) and g.daily_streak == 1, "cadeau du jour : un seul cadeau par jour")
	check(g.daily_available(1001) and g.daily_upcoming_day(1001) == 2 and g.daily_claimed_days(1001) == 1, "cadeau du jour : série au jour 2 le lendemain")
	for d in range(1001, 1007):
		g.claim_daily_reward(d)
	check(g.daily_streak == 7, "cadeau du jour : série complète de 7 jours")
	check(g.daily_upcoming_day(1007) == 1 and float(g.daily_reward_for_day(7).money) > float(g.daily_reward_for_day(1).money), "cadeau du jour : jour 7 plus gros et série bouclée au 8e jour")
	check(g.claim_daily_reward(1007) and g.daily_streak == 1, "cadeau du jour : nouvelle série après le jour 7")
	check(g.daily_available(1009) and g.daily_upcoming_day(1009) == 1 and g.daily_claimed_days(1009) == 0, "cadeau du jour : série interrompue remise à zéro")
	check(g.claim_daily_reward(1009) and not g.daily_available(1008) and not g.claim_daily_reward(1008), "cadeau du jour : horloge reculée refusée")
	g.save_game()
	var g_load := TycoonGame.new()
	g_load.setup(1)
	check(g_load.load_game() and g_load.daily_last_day == 1009 and g_load.daily_streak == 1, "cadeau du jour : jour et série sauvegardés")
	g_load.start_fresh(false)
	check(g_load.daily_last_day == -1 and g_load.daily_streak == 0 and g_load.daily_available(), "cadeau du jour : réinitialisé en nouvelle partie")
	g_load.free()
	# Sauvegarde ancienne sans champs daily_* : valeurs par défaut.
	var saved_data: Dictionary = g._read_save_file(TycoonGame.save_path)
	saved_data.erase("daily_last_day")
	saved_data.erase("daily_streak")
	var fw := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	fw.store_string(JSON.stringify(saved_data))
	fw.close()
	var g_old := TycoonGame.new()
	g_old.setup(2)
	check(g_old.load_game() and g_old.daily_last_day == -1 and g_old.daily_streak == 0 and g_old.daily_available(50), "cadeau du jour : ancienne sauvegarde sans champs daily_* tolérée")
	g_old.free()
	# Champs daily_* mal typés : valeurs par défaut sûres.
	saved_data["daily_last_day"] = "hier"
	saved_data["daily_streak"] = {"x": 1}
	fw = FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	fw.store_string(JSON.stringify(saved_data))
	fw.close()
	var g_bad := TycoonGame.new()
	g_bad.setup(3)
	check(g_bad.load_game() and g_bad.daily_last_day == -1 and g_bad.daily_streak == 0, "cadeau du jour : champs daily_* mal typés ignorés")
	g_bad.free()
	g.delete_save_files()
	g.free()
	# Boost ×2 : réparations et accueil accélérés, recharge après expiration.
	var gb := TycoonGame.new()
	gb.setup(89)
	gb.start_fresh(false)
	check(gb.boost_available() and not gb.boost_active() and is_equal_approx(gb.boost_multiplier(), 1.0), "boost : prêt au départ")
	var dev_id := str(gb.c.devices[0].id)
	var base_job := {"job_id": "job_b", "customer_id": "cust_b", "device_id": dev_id, "base_time": 10.0, "remaining": 10.0, "price": 50.0, "quoted": 50.0, "material_cost": 0.0, "state": "in_progress"}
	gb.bench_jobs["bench_1"] = base_job.duplicate(true)
	gb._tick_benches(1.0)
	var drop_normal := 10.0 - float(gb.bench_jobs["bench_1"].remaining)
	gb.bench_jobs["bench_1"] = base_job.duplicate(true)
	check(gb.activate_boost(), "boost : activation immédiate")
	check(gb.boost_active() and is_equal_approx(gb.boost_multiplier(), 2.0) and not gb.activate_boost(), "boost : ×2 actif et non cumulable")
	gb._tick_benches(1.0)
	var drop_boost := 10.0 - float(gb.bench_jobs["bench_1"].remaining)
	check(drop_normal > 0.0 and drop_boost > drop_normal * 1.9, "boost : réparation accélérée ×2 (%.2f → %.2f par seconde)" % [drop_normal, drop_boost])
	gb.customers.append({"id": "cust_b", "name": "B", "arrived": true, "is_in_intake": true, "intake_complete": false, "checkout_pending": false, "device_ids": [dev_id], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0, "budget": 1.0, "rep_mult": 1.0, "patience_mult": 1.0})
	gb.intakes = [{"customer_id": "cust_b", "employee_id": TycoonGame.FREE_AGENT, "remaining": 10.0, "total": 10.0}]
	gb._tick_reception(1.0)
	var intake_drop := 10.0 - float(gb.intakes[0].remaining)
	check(intake_drop > 1.9, "boost : accueil (intake) accéléré ×2 (%.2f s retirées)" % intake_drop)
	gb._tick_boost(TycoonGame.BOOST_DURATION + 0.01)
	check(not gb.boost_active() and gb.boost_cooldown > 0.0 and not gb.activate_boost(), "boost : fin du boost et recharge engagée")
	gb._tick_boost(TycoonGame.BOOST_COOLDOWN + 0.01)
	check(gb.boost_available() and is_equal_approx(gb.boost_multiplier(), 1.0), "boost : de nouveau disponible après recharge")
	gb.free()
	var gc := TycoonGame.new()
	gc.setup(91)
	gc.start_fresh(false)
	gc.activate_boost()
	var rem_tick := gc.boost_remaining
	gc.tick(0.5)
	check(gc.boost_active() and gc.boost_remaining < rem_tick - 0.49, "boost : décompte via tick() complet (%.2f s restantes)" % gc.boost_remaining)
	gc.free()
	# Bonus de retour hors ligne (popup « Bon retour ! »).
	var go := TycoonGame.new()
	go.setup(90)
	go.start_fresh(false)
	check(go.last_offline_summary.is_empty() and not go.claim_offline_bonus(), "bonus de retour : indisponible sans absence")
	var off_m_before := go.money
	var off_r_before := go.reputation
	var off_xp_before := go.xp
	check(go.apply_offline_progress(Time.get_unix_time_from_system() - 3600.0), "bonus de retour : progression hors ligne appliquée")
	var off_sum: Dictionary = go.last_offline_summary
	check(not off_sum.is_empty() and float(off_sum.get("money", 0.0)) > 0.0 and int(off_sum.get("repairs", 0)) > 0, "bonus de retour : résumé hors ligne enregistré")
	check(is_equal_approx(float(off_sum.get("money", 0.0)), go.money - off_m_before) and absf(float(off_sum.get("reputation", 0.0)) - (go.reputation - off_r_before)) < 0.01 and int(off_sum.get("xp", 0)) == go.xp - off_xp_before, "bonus de retour : gains affichés = gains crédités (commandes et contrats inclus)")
	check(float(off_sum.get("extra_money", 0.0)) > 0.0 and is_equal_approx(float(off_sum.money) - float(off_sum.extra_money), float(off_sum.repairs) * 35.0), "bonus de retour : part commandes/contrats séparée du butin de base")
	check(go.claim_offline_bonus() and go.boost_active() and go.last_offline_summary.is_empty() and not go.claim_offline_bonus(), "bonus de retour : récupéré une fois et boost ×2 offert")
	go.free()

func _test_repair_pass() -> void:
	print("[3e] Passe de réparation gratuite (7 jours, 15 paliers, points, récompenses, hors ligne)")
	TycoonGame.save_path = "user://savegame_test.json"
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(310)
	g.start_fresh(false)
	var def: Dictionary = g.repair_pass_def()
	var tiers: Array = g.repair_pass_tiers()
	var thresholds_ok := tiers.size() == 15
	var rewards_ok := true
	var total_money := 0.0
	var total_rep := 0.0
	var total_xp := 0
	for i in tiers.size():
		var td: Dictionary = tiers[i]
		if int(td.get("tier", 0)) != i + 1 or int(td.get("points", 0)) != (i + 1) * 100:
			thresholds_ok = false
		var money_v := float(td.get("money", 0.0))
		var rep_v := float(td.get("rep", 0.0))
		var xp_v := int(td.get("xp", 0))
		if money_v <= 0.0 or rep_v <= 0.0 or xp_v <= 0 or td.has("cost") or td.has("price"):
			rewards_ok = false
		total_money += money_v
		total_rep += rep_v
		total_xp += xp_v
	check(thresholds_ok and int(def.get("duration_days", 0)) == 7 and int(def.get("points_per_repair", 0)) == 10 and int(def.get("satisfied_bonus", 0)) == 5, "passe : 15 paliers de 100 pts (100 → 1500), durée 7 jours, +10 pts/réparation et +5 si client satisfait")
	check(rewards_ok and is_equal_approx(total_money, 2640.0) and is_equal_approx(total_rep, 93.0) and total_xp == 320, "passe : 15 récompenses gratuites (total %s, %d rép., %d XP)" % [g.fmt_money(total_money), int(round(total_rep)), total_xp])
	var initial_claimed: Array = g.repair_pass.get("claimed", [])
	check(int(g.repair_pass.get("season", 0)) == 1 and int(g.repair_pass.get("points", -1)) == 0 and initial_claimed.is_empty() and g.repair_pass_remaining() > 6.9 * TycoonGame.DAY_SECONDS and g.repair_pass_remaining() <= 7.0 * TycoonGame.DAY_SECONDS, "passe : état initial (saison 1, 0 pt, 7 jours restants)")
	check(g.add_repair_pass_points(95) == 95 and int(g.repair_pass.points) == 95 and int(g.repair_pass_info().tier) == 0 and not g.claim_repair_pass_tier(1), "passe : 95 pts → palier 1 pas encore atteint et non récupérable")
	check(g.add_repair_pass_points(5) == 5 and int(g.repair_pass.points) == 100 and int(g.repair_pass_info().tier) == 1, "passe : 100 pts → palier 1 atteint")
	var m1 := g.money
	var r1 := g.reputation
	var xp1 := g.xp
	check(g.claim_repair_pass_tier(1) and is_equal_approx(g.money, m1 + 40.0) and is_equal_approx(g.reputation, r1 + 2.0) and g.xp == xp1 + 10, "passe : palier 1 récupéré → +40 €, +2 rép., +10 XP")
	check(not g.claim_repair_pass_tier(1) and not g.claim_repair_pass_tier(2) and g.repair_pass_tier_claimed(1), "passe : récompense unique, palier 2 verrouillé à 100 pts")
	var dev: Dictionary = g.c.devices[0]
	var cust_ok := _make_test_customer("cust_pass_ok", str(dev.id))
	cust_ok.satisfaction = 0.80
	g.customers.append(cust_ok)
	g.bench_completed["bench_1"] = {"job_id": "job_pass_ok", "customer_id": "cust_pass_ok", "device_id": str(dev.id), "base_time": 1.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "in_progress"}
	g._complete_checkout("bench_1", "cust_pass_ok")
	check(int(g.repair_pass.points) == 115, "passe : checkout client satisfait (80 %) → +15 pts")
	var cust_low := _make_test_customer("cust_pass_low", str(dev.id))
	cust_low.satisfaction = 0.50
	g.customers.append(cust_low)
	g.bench_completed["bench_1"] = {"job_id": "job_pass_low", "customer_id": "cust_pass_low", "device_id": str(dev.id), "base_time": 1.0, "remaining": 0.0, "price": 100.0, "quoted": 100.0, "material_cost": 0.0, "state": "in_progress"}
	g._complete_checkout("bench_1", "cust_pass_low")
	check(int(g.repair_pass.points) == 125, "passe : checkout client non satisfait → +10 pts")
	check(g.add_repair_pass_points(99999) == 1375 and int(g.repair_pass.points) == 1500, "passe : points plafonnés à 1500")
	var all_claimed := true
	for n in range(2, 16):
		if not g.claim_repair_pass_tier(n):
			all_claimed = false
	var claimed_all: Array = g.repair_pass.get("claimed", [])
	check(all_claimed and claimed_all.size() == 15 and g.add_repair_pass_points(10) == 0, "passe : 15 paliers récupérables une seule fois et points bloqués au plafond")
	g.repair_pass["ends_at"] = Time.get_unix_time_from_system() + 3.0 * TycoonGame.DAY_SECONDS
	g.save_game()
	var g_load := TycoonGame.new()
	g_load.setup(1)
	var loaded_ok := g_load.load_game()
	var loaded_claimed: Array = g_load.repair_pass.get("claimed", [])
	check(loaded_ok and int(g_load.repair_pass.points) == 1500 and loaded_claimed.size() == 15 and int(g_load.repair_pass.season) == int(g.repair_pass.season) and is_equal_approx(float(g_load.repair_pass.ends_at), float(g.repair_pass.ends_at)), "passe : points, 15 paliers récupérés, saison et échéance sauvegardés/chargés")
	g_load.free()
	# Ancienne sauvegarde sans repair_pass : passe neuf valide.
	var saved_data: Dictionary = g._read_save_file(TycoonGame.save_path)
	saved_data.erase("repair_pass")
	var fw := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	fw.store_string(JSON.stringify(saved_data))
	fw.close()
	var g_old := TycoonGame.new()
	g_old.setup(2)
	var old_ok := g_old.load_game()
	var old_claimed: Array = g_old.repair_pass.get("claimed", [])
	check(old_ok and g_old.repair_pass_tiers().size() == 15 and int(g_old.repair_pass.get("points", -1)) == 0 and old_claimed.is_empty() and g_old.repair_pass_remaining() > 6.9 * TycoonGame.DAY_SECONDS, "passe : ancienne sauvegarde sans repair_pass → passe neuf valide (7 jours, 0 pt)")
	g_old.free()
	# Champs mal typés : nettoyés sans erreur, paliers incohérents retirés.
	saved_data["repair_pass"] = {"season": -3, "points": 250, "claimed": [1, "x", 2, 2, 99, -1], "ends_at": 0}
	fw = FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	fw.store_string(JSON.stringify(saved_data))
	fw.close()
	var g_bad := TycoonGame.new()
	g_bad.setup(3)
	var bad_ok := g_bad.load_game()
	var bad_claimed: Array = g_bad.repair_pass.get("claimed", [])
	check(bad_ok and int(g_bad.repair_pass.get("season", 0)) == 1 and int(g_bad.repair_pass.get("points", -1)) == 250 and bad_claimed == [1, 2] and g_bad.repair_pass_remaining() > 6.9 * TycoonGame.DAY_SECONDS, "passe : champs mal typés nettoyés (saison 1, 250 pts, paliers 1–2 valides, échéance neuve)")
	g_bad.free()
	# Expiration en jeu : nouveau passe, points et récompenses remis à zéro.
	var g_time := TycoonGame.new()
	g_time.setup(314)
	g_time.start_fresh(false)
	g_time.repair_pass = {"season": 2, "points": 500, "claimed": [1, 2, 3, 4], "ends_at": 10000.0}
	check(not g_time.refresh_repair_pass(9999.0) and int(g_time.repair_pass.points) == 500, "passe : actif avant l'échéance")
	var dur := g_time.repair_pass_duration()
	var exp_claimed: Array = []
	var expired := g_time.refresh_repair_pass(10000.0)
	if expired:
		exp_claimed = g_time.repair_pass.get("claimed", [])
	check(expired and int(g_time.repair_pass.season) == 3 and int(g_time.repair_pass.points) == 0 and exp_claimed.is_empty() and is_equal_approx(float(g_time.repair_pass.ends_at), 10000.0 + dur) and g_time.repair_pass_time_left_text(10000.0).begins_with("7 j"), "passe : expiration → saison suivante, points et récompenses remis à zéro, nouveau délai de 7 jours")
	g_time.free()
	# Expiration réelle via tick() et refus de réclamation de l'ancien passe.
	var g_tick := TycoonGame.new()
	g_tick.setup(315)
	g_tick.start_fresh(false)
	g_tick.repair_pass = {"season": 3, "points": 350, "claimed": [1, 2, 3], "ends_at": Time.get_unix_time_from_system() - 1.0}
	g_tick.tick(0.1)
	var tick_claimed: Array = g_tick.repair_pass.get("claimed", [])
	check(int(g_tick.repair_pass.get("season", 0)) == 4 and int(g_tick.repair_pass.get("points", -1)) == 0 and tick_claimed.is_empty(), "passe : expiration décomptée par tick() → saison suivante, points et paliers remis à zéro")
	check(not g_tick.claim_repair_pass_tier(1) and g_tick.repair_pass_info().claimable.is_empty(), "passe : réclamation de l'ancien passe refusée après expiration")
	g_tick.free()
	# Hors ligne : 5 pts par réparation, plafond 300 par retour (2 établis → 90 réparations, 450 pts bruts plafonnés).
	var now := Time.get_unix_time_from_system()
	var off := TycoonGame.new()
	off.setup(311)
	off.start_fresh(false)
	off.bench_levels["bench_2"] = 0
	off.bench_staff["bench_2"] = TycoonGame.FREE_AGENT
	off.bench_jobs["bench_2"] = null
	off.bench_completed["bench_2"] = null
	var off_before := int(off.repair_pass.get("points", 0))
	check(off.apply_offline_progress(now - 3600.0), "passe hors ligne : progression hors ligne appliquée (2 établis)")
	var off_sum: Dictionary = off.last_offline_summary
	var off_pts := int(off_sum.get("pass_points", 0))
	var off_repairs := int(off_sum.get("repairs", 0))
	check(off_repairs >= 60 and off_pts == 300 and int(off.repair_pass.points) == off_before + off_pts, "passe hors ligne : %d réparations → +%d pts (5 pts/réparation, plafond 300 atteint)" % [off_repairs, off_pts])
	var off_claimable: Array = off.repair_pass_info().claimable
	check(off_claimable.size() == 3 and int(off.repair_pass_info().tier) == 3, "passe hors ligne : 300 pts crédités et 3 paliers atteints sans réclamation automatique")
	off.free()
	# Échéance dépassée pendant l'absence : nouveau passe puis points hors ligne sur ce nouveau passe.
	var now2 := Time.get_unix_time_from_system()
	var g_exp := TycoonGame.new()
	g_exp.setup(312)
	g_exp.start_fresh(false)
	g_exp.repair_pass = {"season": 4, "points": 900, "claimed": [1, 2, 3], "ends_at": now2 - 10.0}
	g_exp.save_game()
	g_exp.free()
	var exp_data: Dictionary = g._read_save_file(TycoonGame.save_path)
	exp_data["saved_at"] = now2 - 3600.0
	fw = FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	fw.store_string(JSON.stringify(exp_data))
	fw.close()
	var g_new := TycoonGame.new()
	g_new.setup(313)
	var new_ok := g_new.load_game()
	var new_claimed: Array = g_new.repair_pass.get("claimed", [])
	var exp_pts := int(g_new.last_offline_summary.get("pass_points", 0))
	check(new_ok and int(g_new.repair_pass.get("season", 0)) == 5 and new_claimed.is_empty() and exp_pts > 0 and int(g_new.repair_pass.points) == exp_pts and g_new.repair_pass_remaining() > 6.9 * TycoonGame.DAY_SECONDS, "passe hors ligne : échéance dépassée → nouveau passe (saison 5, anciens points effacés) et points hors ligne crédités")
	g_new.free()
	g.free()
	_clean_saves()

func _checkout_parts_probe(g: TycoonGame, cust_id: String, satisfaction: float, quoted: float = 100.0) -> float:
	var cust := _make_test_customer(cust_id, "PhoneScreen")
	cust.intake_complete = true
	cust.satisfaction = satisfaction
	g.customers.append(cust)
	g.bench_completed["bench_1"] = {"job_id": "job_" + cust_id, "customer_id": cust_id, "device_id": "PhoneScreen", "base_time": 1.0, "remaining": 0.0, "price": quoted, "quoted": quoted, "material_cost": 0.0, "state": "completed"}
	g._complete_checkout("bench_1", cust_id)
	return float(g.ops.review_history[0].get("rating", 0.0))

func _test_parts_policy() -> void:
	print("[3f] Politique qualité des pièces (3 profils, impacts chiffrés, Réserve, sauvegarde)")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(320)
	g.start_fresh(false)
	var def := g.parts_policy_def()
	var ids: Array = []
	for profile in g.parts_policy_profiles():
		ids.append(str(profile.get("id", "")))
	check(ids == ["economy", "standard", "premium"] and str(def.get("default", "")) == "standard" and g.parts_policy_room_id() == "storage" and is_equal_approx(float(def.get("base_warranty_threshold", 0.0)), 3.4), "pièces : 3 profils (Économique, Standard, Premium), Standard par défaut, sélecteur dans la Réserve, seuil de base 3,4")
	var econ := g.parts_policy_def_by_id("economy")
	var std := g.parts_policy_def_by_id("standard")
	var prem := g.parts_policy_def_by_id("premium")
	check(is_equal_approx(float(econ.get("cost_mult", 0.0)), 0.70) and is_equal_approx(float(econ.get("quality_delta", 0.0)), -0.08) and is_equal_approx(float(econ.get("warranty_threshold_delta", 0.0)), 0.30) and is_equal_approx(float(econ.get("satisfaction_delta", 0.0)), -0.06), "pièces : Économique = coût ×0,70, qualité −0,08, garantie +0,30 (seuil 3,70), satisfaction −0,06")
	check(is_equal_approx(float(std.get("cost_mult", 0.0)), 1.0) and is_equal_approx(float(std.get("quality_delta", 0.0)), 0.0) and is_equal_approx(float(std.get("warranty_threshold_delta", 0.0)), 0.0) and is_equal_approx(float(std.get("satisfaction_delta", 0.0)), 0.0), "pièces : Standard = référence neutre (coût ×1,00, qualité 0, garantie 3,40, satisfaction 0)")
	check(is_equal_approx(float(prem.get("cost_mult", 0.0)), 1.40) and is_equal_approx(float(prem.get("quality_delta", 0.0)), 0.12) and is_equal_approx(float(prem.get("warranty_threshold_delta", 0.0)), -0.30) and is_equal_approx(float(prem.get("satisfaction_delta", 0.0)), 0.08), "pièces : Premium = coût ×1,40, qualité +0,12, garantie −0,30 (seuil 3,10), satisfaction +0,08")
	check(g.parts_policy_active_id() == "standard" and is_equal_approx(g.parts_policy_warranty_threshold(), 3.4), "pièces : nouvelle partie → Standard actif et seuil de garantie 3,40")
	check(not g.set_parts_policy("premium") and g.parts_policy_active_id() == "standard", "pièces : changement refusé tant que la Réserve est verrouillée")
	g.add_full_money()
	g.add_full_reputation()
	g.upgrade_shop()
	g.upgrade_shop()
	check(g.unlock_room("storage"), "pièces : Réserve débloquée (Atelier Moderne)")
	check(not g.set_parts_policy("inconnu") and g.parts_policy_active_id() == "standard", "pièces : profil inconnu refusé")
	check(g.set_parts_policy("economy") and g.parts_policy_active_id() == "economy" and is_equal_approx(g.parts_policy_cost_mult(), 0.70) and is_equal_approx(g.parts_policy_warranty_threshold(), 3.7) and is_equal_approx(g.repair_quality_modifier("bench_1"), 0.92), "pièces : Économique actif → coût ×0,70, qualité ×0,92, seuil garantie 3,70")
	check(g.set_parts_policy("standard") and is_equal_approx(g.parts_policy_cost_mult(), 1.0) and is_equal_approx(g.parts_policy_warranty_threshold(), 3.4) and is_equal_approx(g.repair_quality_modifier("bench_1"), 1.0), "pièces : Standard actif → coût ×1,00, qualité ×1,00, seuil garantie 3,40")
	check(g.set_parts_policy("premium") and is_equal_approx(g.parts_policy_cost_mult(), 1.40) and is_equal_approx(g.parts_policy_warranty_threshold(), 3.1) and is_equal_approx(g.repair_quality_modifier("bench_1"), 1.12), "pièces : Premium actif → coût ×1,40, qualité ×1,12, seuil garantie 3,10")
	# Checkout : coût des pièces (base 15 € pour PhoneScreen à 100 €), avis et satisfaction.
	var gc := TycoonGame.new()
	gc.setup(321)
	gc.start_fresh(false)
	gc.unlocked_rooms["storage"] = true
	var expected_nets := {"economy": 89.5, "standard": 85.0, "premium": 79.0}
	var net_ok := true
	var ratings: Dictionary = {}
	var rating_ok := true
	var sat_ok := true
	var sat_values: Dictionary = {}
	for pid in ["economy", "standard", "premium"]:
		gc.set_parts_policy(pid)
		var need_money := float(gc.staffing_need_rewards().get("money", 0.0))
		var money_before := gc.money
		gc.ops.satisfaction = 0.72
		var sat_before := float(gc.ops.satisfaction)
		var got_rating := _checkout_parts_probe(gc, "cust_parts_" + pid, 0.65)
		if absf((gc.money - money_before) - (float(expected_nets[pid]) + need_money)) > 0.01:
			net_ok = false
		var exp_quality := {"economy": 0.92, "standard": 1.0, "premium": 1.12}
		var exp_sat := {"economy": 0.65 - 0.06, "standard": 0.65, "premium": 0.65 + 0.08}
		var exp_rating := TycoonGame.RATING_BASE + TycoonGame.RATING_QUALITY_WEIGHT * gc.quality_factor(float(exp_quality[pid])) + TycoonGame.RATING_PATIENCE_WEIGHT * float(exp_sat[pid])
		if absf(got_rating - exp_rating) > 0.001:
			rating_ok = false
		if absf(float(gc.ops.satisfaction) - lerpf(sat_before, got_rating / 5.0, 0.12)) > 0.0001:
			sat_ok = false
		ratings[pid] = got_rating
		sat_values[pid] = float(gc.ops.satisfaction)
	check(net_ok, "pièces : checkout 100 € (pièce difficulté 3, coût de base 15 €) → net 89,50 € Économique / 85,00 € Standard / 79,00 € Premium")
	check(rating_ok and float(ratings.economy) < float(ratings.standard) and float(ratings.standard) < float(ratings.premium), "pièces : satisfaction et qualité modifient l'avis → note %.2f Économique < %.2f Standard < %.2f Premium" % [float(ratings.economy), float(ratings.standard), float(ratings.premium)])
	check(sat_ok and float(sat_values.economy) < float(sat_values.standard) and float(sat_values.standard) < float(sat_values.premium), "pièces : satisfaction de l'atelier mise à jour par l'avis (%.3f < %.3f < %.3f)" % [float(sat_values.economy), float(sat_values.standard), float(sat_values.premium)])
	gc.free()
	# Garantie : le seuil dépend du profil (3,70 Économique / 3,40 Standard / 3,10 Premium).
	var gw := TycoonGame.new()
	gw.setup(325)
	gw.start_fresh(false)
	gw.unlocked_rooms["storage"] = true
	gw.set_parts_policy("premium")
	gw.ops.pending_warranty = 0
	_checkout_parts_probe(gw, "cust_war_prem", 0.55)
	var prem_pending := int(gw.ops.pending_warranty)
	gw.set_parts_policy("standard")
	gw.ops.pending_warranty = 0
	_checkout_parts_probe(gw, "cust_war_std", 0.55)
	var std_pending := int(gw.ops.pending_warranty)
	gw.set_parts_policy("economy")
	gw.ops.pending_warranty = 0
	_checkout_parts_probe(gw, "cust_war_eco", 0.70)
	var eco_pending := int(gw.ops.pending_warranty)
	gw.set_parts_policy("standard")
	gw.ops.pending_warranty = 0
	_checkout_parts_probe(gw, "cust_war_std70", 0.70)
	var std70_pending := int(gw.ops.pending_warranty)
	check(prem_pending == 0 and std_pending == 1 and eco_pending == 1 and std70_pending == 0, "pièces : garantie → 55 % déclenche en Standard mais pas en Premium ; 70 % déclenche en Économique mais pas en Standard")
	gw.free()
	# Passe de réparation : le bonus « client satisfait » utilise la satisfaction ajustée par la politique.
	var gp := TycoonGame.new()
	gp.setup(327)
	gp.start_fresh(false)
	gp.unlocked_rooms["storage"] = true
	gp.set_parts_policy("premium")
	var pass_p0 := int(gp.repair_pass.points)
	_checkout_parts_probe(gp, "cust_pass_prem", 0.66)
	var pass_prem := int(gp.repair_pass.points) - pass_p0
	gp.set_parts_policy("standard")
	pass_p0 = int(gp.repair_pass.points)
	_checkout_parts_probe(gp, "cust_pass_std", 0.66)
	var pass_std := int(gp.repair_pass.points) - pass_p0
	gp.set_parts_policy("economy")
	pass_p0 = int(gp.repair_pass.points)
	_checkout_parts_probe(gp, "cust_pass_eco", 0.72)
	var pass_eco := int(gp.repair_pass.points) - pass_p0
	check(pass_prem == 15 and pass_std == 10 and pass_eco == 10, "pièces : satisfaction ajustée pour le passe (66 % → +15 Premium, 66 % → +10 Standard, 72 % → +10 Économique)")
	gp.free()
	# Sauvegarde, ancienne sauvegarde, valeurs mal typées et nouvelle partie.
	g.set_parts_policy("premium")
	check(g.save_game(), "pièces : sauvegarde écrite")
	var parsed_save = JSON.parse_string(FileAccess.get_file_as_string(TycoonGame.save_path))
	check(parsed_save is Dictionary and str((parsed_save as Dictionary).get("parts_policy", "")) == "premium" and int((parsed_save as Dictionary).get("save_version", 0)) == TycoonGame.SAVE_VERSION and TycoonGame.SAVE_VERSION == 2, "pièces : champ parts_policy sauvegardé (premium), version de sauvegarde 2 inchangée")
	var g_load := TycoonGame.new()
	g_load.setup(322)
	check(g_load.load_game() and g_load.parts_policy_active_id() == "premium" and is_equal_approx(g_load.parts_policy_cost_mult(), 1.40) and is_equal_approx(g_load.parts_policy_warranty_threshold(), 3.1), "pièces : profil Premium et effets restaurés après chargement")
	g_load.free()
	var saved_data: Dictionary = g._read_save_file(TycoonGame.save_path)
	saved_data.erase("parts_policy")
	var fw := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	fw.store_string(JSON.stringify(saved_data))
	fw.close()
	var g_old := TycoonGame.new()
	g_old.setup(323)
	check(g_old.load_game() and g_old.parts_policy_active_id() == "standard" and is_equal_approx(g_old.parts_policy_warranty_threshold(), 3.4), "pièces : ancienne sauvegarde sans champ → repli Standard neutre")
	g_old.free()
	var bad_values: Array = [42, "inconnu", ["economy"], {"id": "premium"}]
	var bad_ok := true
	for bad_value in bad_values:
		saved_data["parts_policy"] = bad_value
		fw = FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
		fw.store_string(JSON.stringify(saved_data))
		fw.close()
		var g_bad := TycoonGame.new()
		g_bad.setup(324)
		var bad_loaded := g_bad.load_game()
		if not (bad_loaded and g_bad.parts_policy_active_id() == "standard"):
			bad_ok = false
		g_bad.free()
	check(bad_ok, "pièces : valeurs mal typées ou inconnues → repli Standard")
	g.start_fresh(false)
	check(g.parts_policy_active_id() == "standard" and not g.unlocked_rooms.has("storage"), "pièces : nouvelle partie → Standard et sélecteur de nouveau lié à la Réserve")
	g.free()
	_clean_saves()

func _test_local_missions() -> void:
	print("[3g] Missions locales variées (pioche, 5 types, bonus 3 réussites, sauvegarde)")
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(330)
	g.start_fresh(false)
	var def: Dictionary = g.local_missions_def()
	var types: Dictionary = {}
	var ids: Array = []
	var starter_id := str(def.get("starter_id", ""))
	for raw in g.local_mission_templates():
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		types[str(raw.get("type", ""))] = true
		ids.append(str(raw.get("id", "")))
	var all_types := true
	for t in ["repairs", "category", "min_rating", "no_warranty_streak", "equipment"]:
		if not types.has(t):
			all_types = false
	check(all_types and g.local_mission_types() == ["repairs", "category", "min_rating", "no_warranty_streak", "equipment"] and g.local_missions_bonus_step() == 3 and is_equal_approx(g.local_missions_bonus_money(), 300.0) and is_equal_approx(g.local_missions_bonus_rep(), 40.0) and g.local_missions_bonus_xp() == 50, "missions : 5 types (réparations, catégorie, note minimale, série sans garantie, équipement), bonus tous les 3 succès (+300 €, +40 rép., +50 XP)")
	check(ids.size() == 11 and ids.count(starter_id) == 1 and is_equal_approx(float(g.local_mission_template("mission_rating_4").get("min_rating", 0.0)), 4.0) and is_equal_approx(float(g.local_mission_template("mission_rating_42_1").get("min_rating", 0.0)), 4.2) and int(g.local_mission_template("mission_rating_42_1").get("target", 0)) == 1 and int(g.local_mission_template("mission_streak_4").get("target", 0)) == 4 and str(g.local_mission_template("mission_category_tablette").get("category", "")) == "Tablette" and int(g.local_mission_template("mission_equipment_1").get("target", 0)) == 1 and int(g.local_mission_template("mission_equipment_2").get("target", 0)) == 2 and g.local_mission_type_label("no_warranty_streak") == "SÉRIE SANS GARANTIE", "missions : pioche de 11 cartes paramétrées (réparations 5/6, 3 catégories, notes 4,0 et 4,2, séries 3/4, équipements 1/2) et libellés de type")
	var cur: Dictionary = g.local_mission_current()
	check(str(cur.get("id", "")) == starter_id and str(cur.get("type", "")) == "repairs" and int(cur.get("target", 0)) == 5 and int(cur.get("progress", -1)) == 0 and int(g.ops.objective_target) == 5 and int(g.ops.objective_progress) == 0 and is_equal_approx(float(cur.get("money", 0.0)), 150.0) and is_equal_approx(float(cur.get("rep", 0.0)), 20.0), "missions : nouvelle partie → première carte « Réparer 5 appareils » (0/5, +150 €, +20 rép.)")
	var deck_ids: Array = g.ops.get("mission_deck", [])
	var deck_unique: Dictionary = {}
	var deck_ok := deck_ids.size() == 10 and not deck_ids.has(starter_id)
	for did in deck_ids:
		if not ids.has(did):
			deck_ok = false
		deck_unique[did] = true
	check(deck_ok and deck_unique.size() == deck_ids.size(), "missions : pioche initiale de 10 cartes uniques sans la carte de départ")
	# Type 1 : réparations (carte de départ, 5 appareils).
	g.ops["mission_deck"] = ["mission_equipment_1"]
	var dev_s: Dictionary = g.device_by_id("PhoneScreen")
	var money0 := g.money
	var rep0 := g.reputation
	for i in 4:
		g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	check(int(g.local_mission_current().get("progress", -1)) == 4 and int(g.ops.objective_progress) == 4 and g.local_mission_total_completed() == 0 and is_equal_approx(g.money, money0) and is_equal_approx(g.reputation, rep0), "missions : réparations → +1 par réparation (4/5, sans récompense avant la cible)")
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	var next_m: Dictionary = g.local_mission_current()
	check(is_equal_approx(g.money - money0, 150.0) and is_equal_approx(g.reputation - rep0, 20.0) and g.local_mission_total_completed() == 1 and g.local_mission_successes() == 1 and g.local_mission_bonus_count() == 0 and int(g.ops.objective_cycle) == 1 and int(g.ops.objective_progress) == 0, "missions : 5e réparation → réussite, +150 € et +20 rép., compteur de bonus 1/3")
	check(str(next_m.get("id", "")) == "mission_equipment_1" and int(next_m.get("progress", -1)) == 0 and g.local_mission_deck_size() == 0 and int(next_m.get("target", 0)) == 1, "missions : réussite → carte suivante piochée dans la pioche (équipement) et pioche vidée")
	# Type 2 : catégorie (Smartphone uniquement).
	g._set_current_local_mission(g._mission_from_template("mission_category_smartphone"))
	g.ops["mission_deck"] = ["mission_repairs_6"]
	var dev_c: Dictionary = g.device_by_id("ConsoleDisk")
	var m_cat0 := g.money
	var r_cat0 := g.reputation
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	g._report_repair_operations(dev_c, 1.0, 1.0, "ConsoleDisk")
	var cat_mid_ok := int(g.local_mission_current().get("progress", -1)) == 2 and is_equal_approx(g.money, m_cat0) and is_equal_approx(g.reputation, r_cat0)
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	check(cat_mid_ok and is_equal_approx(g.money - m_cat0, 170.0) and is_equal_approx(g.reputation - r_cat0, 22.0) and str(g.local_mission_current().get("id", "")) == "mission_repairs_6" and g.local_mission_total_completed() == 2 and g.local_mission_successes() == 2, "missions : catégorie → seules les réparations Smartphone comptent (Console ignorée, 3/3 → +170 €, +22 rép., bonus 2/3)")
	# Type 3 : note minimale (2 avis ≥ 4,0/5) et 3e réussite → bonus.
	g._set_current_local_mission(g._mission_from_template("mission_rating_4"))
	g.ops["mission_deck"] = ["mission_equipment_1"]
	var m_rating0 := g.money
	var r_rating0 := g.reputation
	var xp_rating0 := g.xp
	g._report_repair_operations(dev_s, 1.0, 0.7, "PhoneScreen")
	var rating_low_mid := int(g.local_mission_current().get("progress", -1)) == 0 and is_equal_approx(g.reputation, r_rating0) and is_equal_approx(g.money, m_rating0)
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	var rating_low_ok := rating_low_mid and int(g.local_mission_current().get("progress", -1)) == 1
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	var last_bonus: Dictionary = g.local_mission_last()
	check(rating_low_ok and is_equal_approx(g.money - m_rating0, 480.0) and is_equal_approx(g.reputation - r_rating0, 65.0) and g.xp - xp_rating0 == 50 and g.local_mission_total_completed() == 3 and g.local_mission_successes() == 0 and g.local_mission_bonus_count() == 1 and bool(last_bonus.get("bonus", false)) and is_equal_approx(float(last_bonus.get("bonus_money", 0.0)), 300.0) and is_equal_approx(float(last_bonus.get("bonus_rep", 0.0)), 40.0) and int(last_bonus.get("bonus_xp", 0)) == 50, "missions : note minimale → seuls les avis ≥ 4,0/5 comptent (2/2) ; 3e réussite → +180 € / +25 rép. + bonus +300 € / +40 rép. / +50 XP et compteur remis à 0")
	# Type 4 : série sans garantie (une garantie remet la série à zéro).
	g._set_current_local_mission(g._mission_from_template("mission_streak_3"))
	g.ops["mission_deck"] = ["mission_rating_4"]
	var m_streak0 := g.money
	var r_streak0 := g.reputation
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	var streak_two := int(g.local_mission_current().get("progress", -1)) == 2
	g._report_repair_operations(dev_s, 1.0, 0.0, "PhoneScreen")
	var streak_reset := int(g.local_mission_current().get("progress", -1)) == 0 and int(g.ops.pending_warranty) >= 1 and is_equal_approx(g.reputation, r_streak0 - 2.5)
	var r_after_break := g.reputation
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	var streak_mid := int(g.local_mission_current().get("progress", -1)) == 2
	g._report_repair_operations(dev_s, 1.0, 1.0, "PhoneScreen")
	check(streak_two and streak_reset and streak_mid and is_equal_approx(g.money - m_streak0, 180.0) and is_equal_approx(g.reputation - r_after_break, 25.0) and g.local_mission_total_completed() == 4 and g.local_mission_successes() == 1, "missions : série sans garantie → 2/3, une garantie remet la série à 0 ; 3 réparations propres → +180 €, +25 rép., bonus 1/3")
	# Catégorie Console : les trois catégories de base sont jouables.
	g._set_current_local_mission(g._mission_from_template("mission_category_console"))
	g.ops["mission_deck"] = ["mission_rating_42_1"]
	var m_cons0 := g.money
	var r_cons0 := g.reputation
	for i in 3:
		g._report_repair_operations(dev_c, 1.0, 1.0, "ConsoleDisk")
	check(is_equal_approx(g.money - m_cons0, 170.0) and is_equal_approx(g.reputation - r_cons0, 22.0) and str(g.local_mission_current().get("id", "")) == "mission_rating_42_1" and g.local_mission_successes() == 2, "missions : catégorie Console → 3 réparations Console comptent (3/3 → +170 €, +22 rép., bonus 2/3) et piochent la carte note 4,2/5")
	# Type 5 : équipement (un achat d'équipement réussit la carte ; une réparation non).
	var ge := TycoonGame.new()
	ge.setup(331)
	ge.start_fresh(false)
	ge.money = 1000.0
	ge._set_current_local_mission(ge._mission_from_template("mission_equipment_1"))
	ge.ops["mission_deck"] = ["mission_category_console"]
	var dev_e: Dictionary = ge.device_by_id("PhoneScreen")
	ge._report_repair_operations(dev_e, 1.0, 1.0, "PhoneScreen")
	var equip_no_repair := int(ge.local_mission_current().get("progress", -1)) == 0
	var m_eq0 := ge.money
	var r_eq0 := ge.reputation
	var item_eq: Dictionary = ge.next_room_item("main_workshop")
	var cost_eq := float(item_eq.get("cost", 0.0))
	var bought := ge.purchase_room_item("main_workshop")
	check(equip_no_repair and bought and str(item_eq.get("id", "")) == "chair" and is_equal_approx(ge.money - m_eq0, 160.0 - cost_eq) and is_equal_approx(ge.reputation - r_eq0, 22.0) and ge.local_mission_total_completed() == 1 and ge.local_mission_successes() == 1 and str(ge.local_mission_current().get("id", "")) == "mission_category_console", "missions : équipement → une réparation ne compte pas ; l'achat de la Chaise technicien (250 €) réussit la carte (+160 €, +22 rép.) et pioche la suivante")
	# Équipement 2/2 : progression 1/2 puis réussite au 2e achat.
	ge._set_current_local_mission(ge._mission_from_template("mission_equipment_2"))
	ge.ops["mission_deck"] = ["mission_rating_42_1"]
	ge.money = 5000.0
	var buy_eq1 := ge.purchase_room_item("main_workshop")
	var eq2_mid := buy_eq1 and int(ge.local_mission_current().get("progress", -1)) == 1 and ge.local_mission_total_completed() == 1 and ge.local_mission_deck_size() == 1
	var item_eq2: Dictionary = ge.next_room_item("main_workshop")
	var cost_eq2 := float(item_eq2.get("cost", 0.0))
	var m_eq2 := ge.money
	var r_eq2 := ge.reputation
	var buy_eq2 := ge.purchase_room_item("main_workshop")
	check(eq2_mid and buy_eq2 and str(item_eq2.get("id", "")) == "computer" and is_equal_approx(ge.money - m_eq2, 200.0 - cost_eq2) and is_equal_approx(ge.reputation - r_eq2, 26.0) and ge.local_mission_total_completed() == 2 and str(ge.local_mission_current().get("id", "")) == "mission_rating_42_1", "missions : équipement 2 → 1er achat 1/2 sans réussite, 2e achat (Ordinateur de diagnostic) réussit la carte (+200 €, +26 rép.) et pioche la suivante")
	# Pioche vide : recharge mélangée sans répéter la carte en cours.
	ge._set_current_local_mission(ge._mission_from_template("mission_rating_4"))
	ge.ops["mission_deck"] = []
	var drawn := ge._draw_local_mission()
	var drawn_id := str(drawn.get("id", ""))
	var refill_deck: Array = ge.ops.get("mission_deck", [])
	var refill_unique: Dictionary = {}
	for rid in refill_deck:
		refill_unique[rid] = true
	check(drawn_id != "" and drawn_id != "mission_rating_4" and refill_deck.size() == 9 and refill_unique.size() == 9 and not refill_deck.has(drawn_id) and not refill_deck.has("mission_rating_4"), "missions : pioche vide → recharge de 10 cartes (9 restantes après pioche), sans répéter la carte en cours")
	ge.free()
	# Bonus isolé sur la 3e réussite.
	var gb := TycoonGame.new()
	gb.setup(332)
	gb.start_fresh(false)
	gb.ops["mission_successes"] = 2
	gb.ops["mission_deck"] = ["mission_repairs_6"]
	var bm0 := gb.money
	var br0 := gb.reputation
	var bx0 := gb.xp
	gb._complete_objective()
	check(is_equal_approx(gb.money - bm0, 450.0) and is_equal_approx(gb.reputation - br0, 60.0) and gb.xp - bx0 == 50 and gb.local_mission_successes() == 0 and gb.local_mission_bonus_count() == 1 and str(gb.local_mission_current().get("id", "")) == "mission_repairs_6", "missions : 3e réussite → récompense de la carte (+150 €, +20 rép.) puis bonus (+300 €, +40 rép., +50 XP), compteur remis à 0")
	var bonus_before_cycle := gb.local_mission_bonus_count()
	gb._complete_objective()
	var bonus_after_one := gb.local_mission_bonus_count()
	gb._complete_objective()
	var bonus_after_two := gb.local_mission_bonus_count()
	gb._complete_objective()
	check(bonus_after_one == bonus_before_cycle and bonus_after_two == bonus_before_cycle and gb.local_mission_bonus_count() == 2 and gb.local_mission_successes() == 0 and gb.local_mission_total_completed() == 4, "missions : cycle suivant → aucun bonus avant la 3e réussite suivante, puis 2e bonus à la 6e réussite et compteur remis à 0")
	gb.free()
	# Parcours réel de bout en bout : 5 checkouts encaissés font réussir la carte de départ.
	var gco := TycoonGame.new()
	gco.setup(339)
	gco.start_fresh(false)
	gco.ops["mission_deck"] = ["mission_rating_4"]
	var co_progress_ok := true
	for i in 5:
		_checkout_parts_probe(gco, "cust_mission_co_%d" % i, 1.0)
		if i < 4 and int(gco.local_mission_current().get("progress", -1)) != i + 1:
			co_progress_ok = false
	check(co_progress_ok and gco.local_mission_total_completed() == 1 and gco.local_mission_successes() == 1 and str(gco.local_mission_current().get("id", "")) == "mission_rating_4", "missions : 5 checkouts réels encaissés → progression 1/5 à 4/5, réussite au 5e et pioche de la carte suivante")
	gco.free()
	# Minuterie expirée : carte suivante sans récompense, compteur conservé.
	var gt := TycoonGame.new()
	gt.setup(333)
	gt.start_fresh(false)
	gt.ops["mission_deck"] = ["mission_category_tablette"]
	gt.ops["mission_successes"] = 1
	var tm0 := gt.money
	var tr0 := gt.reputation
	var tcyc := int(gt.ops.objective_cycle)
	var gt_cur: Dictionary = gt.local_mission_current()
	gt_cur["remaining"] = 0.5
	gt._set_current_local_mission(gt_cur)
	gt._tick_operations(1.0)
	check(str(gt.local_mission_current().get("id", "")) == "mission_category_tablette" and int(gt.local_mission_current().get("progress", -1)) == 0 and is_equal_approx(gt.local_mission_remaining(), 300.0) and int(gt.ops.objective_progress) == 0 and is_equal_approx(gt.money, tm0) and is_equal_approx(gt.reputation, tr0) and gt.local_mission_successes() == 1 and int(gt.ops.objective_cycle) == tcyc and gt.local_mission_total_completed() == 0, "missions : minuterie expirée → carte suivante piochée sans récompense, compteur de bonus et cycle conservés")
	gt.free()
	# Sauvegarde / chargement de la pioche.
	var gsv := TycoonGame.new()
	gsv.setup(334)
	gsv.start_fresh(false)
	gsv._set_current_local_mission(gsv._mission_from_template("mission_category_smartphone"))
	var msv := gsv.local_mission_current()
	msv["progress"] = 2
	msv["remaining"] = 123.5
	gsv._set_current_local_mission(msv)
	gsv.ops["mission_deck"] = ["mission_rating_4", "mission_equipment_1"]
	gsv.ops["mission_successes"] = 2
	gsv.ops["mission_total"] = 5
	gsv.ops["mission_bonus_count"] = 1
	gsv.ops["mission_last"] = {"title": "Réparer 3 smartphones", "description": "Terminez 3 réparations de catégorie Smartphone.", "type": "category", "target": 3, "money": 170.0, "rep": 22.0, "xp": 0, "bonus": true, "bonus_money": 300.0, "bonus_rep": 40.0, "bonus_xp": 50}
	check(gsv.save_game(), "missions : sauvegarde écrite")
	var saved_sv: Dictionary = gsv._read_save_file(TycoonGame.save_path)
	var saved_ops_sv: Dictionary = saved_sv.get("ops", {})
	check(int(saved_sv.get("save_version", 0)) == TycoonGame.SAVE_VERSION and TycoonGame.SAVE_VERSION == 2 and saved_ops_sv.has("mission_current") and saved_ops_sv.has("mission_deck") and saved_ops_sv.has("mission_successes") and not saved_sv.has("mission_current"), "missions : état rangé dans ops, version de sauvegarde 2 inchangée et aucun champ racine ajouté")
	var gload := TycoonGame.new()
	gload.setup(335)
	var load_sv_ok := gload.load_game()
	var lm := gload.local_mission_current()
	check(load_sv_ok and str(lm.get("id", "")) == "mission_category_smartphone" and str(lm.get("category", "")) == "Smartphone" and int(lm.get("progress", -1)) == 2 and absf(float(lm.get("remaining", 0.0)) - 123.5) < 0.01 and gload.ops.get("mission_deck", []) == ["mission_rating_4", "mission_equipment_1"] and int(gload.ops.get("mission_successes", -1)) == 2 and int(gload.ops.get("mission_total", -1)) == 5 and int(gload.ops.get("mission_bonus_count", -1)) == 1 and int(gload.ops.get("objective_target", 0)) == 3 and int(gload.ops.get("objective_progress", -1)) == 2 and bool(gload.local_mission_last().get("bonus", false)), "missions : sauvegarde/chargement → carte, progression, minuterie, pioche, compteurs et dernier bonus restaurés")
	gload.free()
	# Rétrocompatibilité : ancienne sauvegarde à objectif unique sans champ mission.
	var old_data: Dictionary = gsv._read_save_file(TycoonGame.save_path)
	var old_ops: Dictionary = old_data.get("ops", {})
	for key in ["mission_current", "mission_deck", "mission_successes", "mission_total", "mission_bonus_count", "mission_last"]:
		old_ops.erase(key)
	old_ops["objective_target"] = 7
	old_ops["objective_progress"] = 3
	old_ops["objective_cycle"] = 2
	old_ops["objective_remaining"] = 77.0
	old_data["ops"] = old_ops
	var sold := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	sold.store_string(JSON.stringify(old_data))
	sold.close()
	var gold := TycoonGame.new()
	gold.setup(336)
	var gold_ok := gold.load_game()
	var old_cur := gold.local_mission_current()
	var old_deck: Array = gold.ops.get("mission_deck", [])
	check(gold_ok and str(old_cur.get("type", "")) == "repairs" and str(old_cur.get("id", "")) == str(gold.local_mission_starter().get("id", "")) and int(old_cur.get("target", 0)) == 7 and int(old_cur.get("progress", -1)) == 3 and int(gold.ops.get("objective_progress", -1)) == 3 and int(gold.ops.get("objective_target", 0)) == 7 and absf(gold.local_mission_remaining() - 77.0) < 0.01 and gold.local_mission_successes() == 0 and gold.local_mission_bonus_count() == 0 and old_deck.size() == 10 and int(gold.ops.get("objective_cycle", 0)) == 2 and gold._loaded_with_changes, "missions : ancienne sauvegarde sans pioche → migration vers la carte de réparations (cible 7, progression 3, 77 s), pioche neuve de 10 cartes et réécriture marquée")
	# La migration doit survivre à un nouvel enregistrement puis rechargement.
	check(gold.save_game(), "missions : sauvegarde après migration")
	var gold_re := TycoonGame.new()
	gold_re.setup(338)
	var gold_re_ok := gold_re.load_game()
	var gold_re_cur := gold_re.local_mission_current()
	check(gold_re_ok and int(gold_re_cur.get("target", 0)) == 7 and int(gold_re_cur.get("progress", -1)) == 3 and absf(gold_re.local_mission_remaining() - 77.0) < 0.01 and gold_re.ops.get("mission_deck", []) == old_deck, "missions : migration persistante → cible 7, progression 3, minuterie 77 s et pioche conservées après sauvegarde/chargement")
	gold_re.free()
	gold.free()
	# Champs de mission mal typés ou inconnus : repli propre et pioche filtrée.
	check(gsv.save_game(), "missions : sauvegarde saine pour le test de champs invalides")
	var bad_data: Dictionary = gsv._read_save_file(TycoonGame.save_path)
	var bad_ops: Dictionary = bad_data.get("ops", {})
	bad_ops["mission_current"] = {"id": "inconnu", "type": "category", "progress": "oups"}
	bad_ops["mission_deck"] = ["inconnue", 42, "mission_rating_4", "mission_rating_4"]
	bad_ops["mission_successes"] = 99
	bad_ops["mission_total"] = "oops"
	bad_ops["mission_bonus_count"] = -5
	bad_ops["mission_last"] = "oops"
	bad_ops["objective_target"] = 4
	bad_ops["objective_progress"] = 2
	bad_ops["objective_remaining"] = 55.0
	bad_data["ops"] = bad_ops
	var sbad := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	sbad.store_string(JSON.stringify(bad_data))
	sbad.close()
	var gbad := TycoonGame.new()
	gbad.setup(337)
	var bad_ok := gbad.load_game()
	var bad_cur := gbad.local_mission_current()
	check(bad_ok and str(bad_cur.get("id", "")) == str(gbad.local_mission_starter().get("id", "")) and int(bad_cur.get("target", 0)) == 4 and int(bad_cur.get("progress", -1)) == 2 and absf(gbad.local_mission_remaining() - 55.0) < 0.01 and gbad.ops.get("mission_deck", []) == ["mission_rating_4"] and gbad.local_mission_successes() == 0 and gbad.local_mission_total_completed() == 0 and gbad.local_mission_bonus_count() == 0 and gbad.local_mission_last().is_empty(), "missions : champs mal typés ou inconnus → repli sur la carte de réparations (migration), pioche filtrée et compteurs nettoyés")
	gbad.free()
	# Nettoyage persistant : pioche manquante et compteur négatif arment la réécriture.
	check(gsv.save_game(), "missions : sauvegarde saine pour le test de nettoyage")
	var clean_data: Dictionary = gsv._read_save_file(TycoonGame.save_path)
	var clean_ops: Dictionary = clean_data.get("ops", {})
	clean_ops.erase("mission_deck")
	clean_ops["mission_bonus_count"] = -5
	clean_data["ops"] = clean_ops
	var sclean := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	sclean.store_string(JSON.stringify(clean_data))
	sclean.close()
	var gclean := TycoonGame.new()
	gclean.setup(340)
	var clean_ok := gclean.load_game()
	var clean_deck: Array = gclean.ops.get("mission_deck", [])
	var clean_deck_unique: Dictionary = {}
	for cid in clean_deck:
		clean_deck_unique[cid] = true
	check(clean_ok and str(gclean.local_mission_current().get("id", "")) == "mission_category_smartphone" and int(gclean.local_mission_current().get("progress", -1)) == 2 and gclean.local_mission_successes() == 2 and gclean.local_mission_total_completed() == 5 and gclean.local_mission_bonus_count() == 0 and clean_deck.size() == 10 and clean_deck_unique.size() == 10 and not clean_deck.has("mission_category_smartphone") and gclean._loaded_with_changes, "missions : pioche manquante et bonus négatif → pioche de 10 cartes reconstruite, compteur remis à 0 et réécriture marquée")
	check(gclean.save_game(), "missions : sauvegarde après nettoyage")
	var gclean2 := TycoonGame.new()
	gclean2.setup(341)
	var clean2_ok := gclean2.load_game()
	check(clean2_ok and gclean2.ops.get("mission_deck", []) == clean_deck and gclean2.local_mission_bonus_count() == 0 and gclean2.local_mission_total_completed() == 5 and str(gclean2.local_mission_current().get("id", "")) == "mission_category_smartphone" and not gclean2._loaded_with_changes, "missions : nettoyage persistant → pioche reconstruite et compteurs conservés au rechargement suivant sans nouvelle réécriture")
	gclean2.free()
	gclean.free()
	gsv.free()
	_clean_saves()
	g.free()

func _test_quality_controls() -> void:
	print("[3h] Contrôles qualité (1 actif, avis/garanties/clients perdus, labels permanents, sauvegarde)")
	TycoonGame.save_path = "user://savegame_test.json"
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(350)
	g.start_fresh(false)
	var defs: Array = g.quality_control_defs()
	var defs_ok := defs.size() == 3
	var metrics_ok := true
	var labels_unique: Dictionary = {}
	var rewards_ok := true
	for raw in defs:
		if typeof(raw) != TYPE_DICTIONARY:
			defs_ok = false
			continue
		var d: Dictionary = raw
		var metrics: Dictionary = {}
		for obj_raw in d.get("objectives", []):
			if typeof(obj_raw) == TYPE_DICTIONARY:
				metrics[str((obj_raw as Dictionary).get("metric", ""))] = true
		if not (metrics.has("reviews") and metrics.has("warranties") and metrics.has("lost_customers")):
			metrics_ok = false
		var lid := str(d.get("label_id", ""))
		if lid == "" or labels_unique.has(lid) or str(d.get("label_name", "")) == "":
			defs_ok = false
		labels_unique[lid] = true
		if float(d.get("money", 0.0)) <= 0.0 or float(d.get("rep", 0.0)) <= 0.0 or int(d.get("xp", 0)) <= 0:
			rewards_ok = false
	check(defs_ok and metrics_ok and rewards_ok and TycoonGame.SAVE_VERSION == 2, "contrôles qualité : 3 contrôles progressifs, chacun avec objectifs avis + garanties + clients perdus, récompenses positives et label unique, SAVE_VERSION 2")
	check(g.quality_active_id() == "" and g.quality_labels().is_empty() and g.quality_control_state().status == "none", "contrôles qualité : nouvelle partie → aucun contrôle actif, aucun label")
	var rows: Array = g.get_menu_rows("contracts")
	var section_ok := false
	for raw in rows:
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("title", "")) == "CONTRÔLES QUALITÉ — 1 ACTIF MAXIMUM":
			section_ok = true
	var start_row := _find_menu_row(rows, "quality_start_quality_welcome")
	var locked_2 := _find_menu_row(rows, "quality_locked_quality_reliability")
	var locked_3 := _find_menu_row(rows, "quality_locked_quality_excellence")
	check(section_ok and typeof(start_row.get("action")) == TYPE_CALLABLE and str(locked_2.get("status", "")) == "Verrouillé" and str(locked_3.get("status", "")) == "Verrouillé" and str(start_row.get("subtitle", "")).contains("Avis clients : 3 requis") and str(start_row.get("subtitle", "")).contains("Garanties : max 0") and str(start_row.get("subtitle", "")).contains("Clients perdus : max 0") and not str(start_row.get("subtitle", "")).contains("3/3") and str(locked_2.get("subtitle", "")).contains("Avis ≥ 4,2/5 : 2 requis"), "contrôles qualité : onglet CONTRATS = section dédiée, exigences affichées avant démarrage (3 requis / max 0), premier contrôle démarrable, suivants verrouillés par label")
	var started := typeof(start_row.get("action")) == TYPE_CALLABLE and bool((start_row.action as Callable).call())
	check(started and g.quality_active_id() == "quality_welcome" and g.quality_control_state().status == "in_progress", "contrôles qualité : démarrage depuis la ligne de l'onglet CONTRATS → contrôle Accueil en cours")
	check(not g.start_quality_control("quality_reliability") and g.quality_active_id() == "quality_welcome" and g.quality_active_control().reviews == 0, "contrôles qualité : un seul contrôle actif à la fois, second démarrage refusé")
	rows = g.get_menu_rows("contracts")
	var active_row := _find_menu_row(rows, "quality_active")
	var abandon_row := _find_menu_row(rows, "quality_abandon")
	var wait_row := _find_menu_row(rows, "quality_locked_quality_reliability")
	var start_gone := _find_menu_row(rows, "quality_start_quality_welcome").is_empty()
	check(int(active_row.get("quality_progress", -1)) == 2 and int(active_row.get("quality_required", 0)) == 3 and str(active_row.get("status", "")) == "En cours" and str(active_row.get("subtitle", "")).contains("Avis clients : 0/3") and str(active_row.get("subtitle", "")).contains("Garanties : 0 (max 0)") and str(active_row.get("subtitle", "")).contains("Clients perdus : 0 (max 0)") and str(active_row.get("price", "")).contains("Label Accueil Soigné") and typeof(abandon_row.get("action")) == TYPE_CALLABLE and str(wait_row.get("status", "")) == "Verrouillé" and start_gone, "contrôles qualité : ligne active = 3 objectifs (avis 0/3, garanties et clients perdus max 0), barre 2/3 objectifs validés, récompense + label permanent, abandon et contrôle suivant verrouillé")
	var dev: Dictionary = g.device_by_id("PhoneScreen")
	g._report_repair_operations(dev, 1.15, 1.0, "PhoneScreen")
	g._report_repair_operations(dev, 1.15, 1.0, "PhoneScreen")
	check(g.quality_control_state().status == "in_progress" and int(g.quality_active_control().reviews) == 2 and int(g.quality_active_control().good_reviews) == 2 and not g.claim_quality_control(), "contrôles qualité : avis comptés pendant le contrôle (2/3), récompense non réclamable avant la cible")
	g._report_repair_operations(dev, 1.15, 1.0, "PhoneScreen")
	var ready_state := g.quality_control_state()
	rows = g.get_menu_rows("contracts")
	var claim_row := _find_menu_row(rows, "quality_claim")
	var ready_row := _find_menu_row(rows, "quality_active")
	check(ready_state.status == "ready" and int(ready_state.met_count) == 3 and int(ready_row.get("quality_progress", -1)) == 3 and str(ready_row.get("status", "")) == "Prêt" and typeof(claim_row.get("action")) == TYPE_CALLABLE, "contrôles qualité : 3 avis + 0 garantie + 0 client perdu → contrôle prêt et ligne de récupération affichée")
	var money_before := g.money
	var rep_before := g.reputation
	var xp_before := g.xp
	var claimed := bool((claim_row.action as Callable).call())
	check(claimed and absf(g.money - money_before - 200.0) < 0.01 and absf(g.reputation - minf(TycoonGame.MAX_REPUTATION, rep_before + 25.0)) < 0.01 and g.xp == mini(TycoonGame.XP_FOR_MAX_LEVEL, xp_before + 20), "contrôles qualité : réclamation → +200 €, +25 rép., +20 XP")
	check(g.quality_active_id() == "" and g.quality_labels() == ["label_welcome"] and not g.claim_quality_control(), "contrôles qualité : récompense unique, label Accueil Soigné enregistré et contrôle retiré de l'actif")
	rows = g.get_menu_rows("contracts")
	var label_row := _find_menu_row(rows, "quality_label_label_welcome")
	var next_start := _find_menu_row(rows, "quality_start_quality_reliability")
	check(not label_row.is_empty() and str(label_row.get("status", "")) == "Permanent" and typeof(next_start.get("action")) == TYPE_CALLABLE, "contrôles qualité : label permanent affiché dans CONTRATS et contrôle Fiabilité débloqué")
	# Une garantie déclenchée avant le contrôle puis résolue pendant ne compte pas.
	g.ops.pending_warranty = 1
	g.ops.warranty_timer = 45.0
	check(g.start_quality_control("quality_reliability"), "contrôles qualité : démarrage du contrôle Fiabilité après le label précédent")
	g._resolve_warranty()
	check(int(g.quality_active_control().warranties) == 0 and int(g.quality_active_control().reviews) == 0 and g.quality_control_state().status == "in_progress", "contrôles qualité : garantie déclenchée avant le démarrage puis résolue pendant → ignorée par le contrôle actif")
	g._report_repair_operations(dev, 0.80, 0.68, "PhoneScreen")
	check(int(g.quality_active_control().reviews) == 1 and int(g.quality_active_control().good_reviews) == 0 and int(g.quality_active_control().warranties) == 0 and is_equal_approx(float(g.quality_good_review_threshold()), 4.2), "contrôles qualité : avis sous 4,2/5 compté dans les avis mais pas dans les avis exigeants, sans garantie au-dessus du seuil (seuil dérivé du contenu)")
	g._report_repair_operations(dev, 1.15, 1.0, "PhoneScreen")
	check(int(g.quality_active_control().good_reviews) == 1 and g.quality_control_state().status == "in_progress", "contrôles qualité : avis ≥ 4,2/5 compté dans l'objectif exigeant (1/2)")
	# Une garantie déclenchée pendant le contrôle fait échouer l'objectif.
	g._report_repair_operations(dev, 0.80, 0.30, "PhoneScreen")
	var failed_state := g.quality_control_state()
	rows = g.get_menu_rows("contracts")
	var warranty_count := int(g.quality_active_control().warranties)
	check(warranty_count == 1 and failed_state.status == "failed" and int(failed_state.met_count) < int(failed_state.total) and not g.claim_quality_control() and _find_menu_row(rows, "quality_claim").is_empty() and typeof(_find_menu_row(rows, "quality_abandon").get("action")) == TYPE_CALLABLE, "contrôles qualité : garantie déclenchée pendant le contrôle → objectif dépassé, contrôle échoué non réclamable immédiatement")
	g._resolve_warranty()
	check(int(g.quality_active_control().warranties) == warranty_count, "contrôles qualité : résolution différée de la garantie → pas de double comptage")
	var ab_row := _find_menu_row(rows, "quality_abandon")
	var abandoned := typeof(ab_row.get("action")) == TYPE_CALLABLE and bool((ab_row.action as Callable).call())
	rows = g.get_menu_rows("contracts")
	check(abandoned and g.quality_active_id() == "" and g.quality_active_control().reviews == 0 and g.quality_active_control().warranties == 0 and g.quality_labels() == ["label_welcome"] and typeof(_find_menu_row(rows, "quality_start_quality_reliability").get("action")) == TYPE_CALLABLE, "contrôles qualité : abandon → compteurs remis à zéro, label précédent conservé et contrôle relançable")
	g.start_quality_control("quality_reliability")
	g._report_repair_operations(dev, 1.15, 1.0, "PhoneScreen")
	g._report_repair_operations(dev, 1.15, 1.0, "PhoneScreen")
	var rel_money := g.money
	var rel_rep := g.reputation
	var rel_xp := g.xp
	var rel_claimed := g.claim_quality_control()
	check(rel_claimed and g.quality_control_state().status == "none" and absf(g.money - rel_money - 320.0) < 0.01 and absf(g.reputation - minf(TycoonGame.MAX_REPUTATION, rel_rep + 35.0)) < 0.01 and g.xp == mini(TycoonGame.XP_FOR_MAX_LEVEL, rel_xp + 30) and g.quality_labels() == ["label_welcome", "label_reliability"], "contrôles qualité : 2e contrôle validé → +320 €, +35 rép., +30 XP et label Fiabilité Certifiée ajouté")
	check(g.start_quality_control("quality_excellence"), "contrôles qualité : contrôle Excellence débloqué après deux labels")
	for i in 4:
		g._report_repair_operations(dev, 1.15, 1.0, "PhoneScreen")
	var exc_ready_row := _find_menu_row(g.get_menu_rows("contracts"), "quality_claim")
	var lost_cust := _make_test_customer("cust_lost_qc", "PhoneScreen")
	lost_cust["place"] = {"kind": "queue", "index": 0}
	g.customers.append(lost_cust)
	g._lose_customer_at(g.customers.size() - 1)
	check(g.quality_control_state().status == "failed" and not exc_ready_row.is_empty() and int(g.quality_active_control().lost_customers) == 1 and not g.claim_quality_control() and _find_menu_row(g.get_menu_rows("contracts"), "quality_claim").is_empty(), "contrôles qualité : contrôle prêt puis client perdu → passage à échoué, réclamation bloquée")
	g.abandon_quality_control()
	g.start_quality_control("quality_excellence")
	for i in 4:
		g._report_repair_operations(dev, 1.15, 1.0, "PhoneScreen")
	var exc_money := g.money
	var exc_rep := g.reputation
	var exc_xp := g.xp
	var exc_claimed := g.claim_quality_control()
	rows = g.get_menu_rows("contracts")
	var permanent_count := 0
	for raw in rows:
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("key", "")).begins_with("quality_label_") and str((raw as Dictionary).get("status", "")) == "Permanent":
			permanent_count += 1
	var all_done_ok := false
	for raw in rows:
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("title", "")) == "Tous les contrôles qualité sont validés":
			all_done_ok = true
	var no_start_left := true
	for raw in rows:
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("key", "")).begins_with("quality_start_"):
			no_start_left = false
	check(exc_claimed and absf(g.money - exc_money - 500.0) < 0.01 and absf(g.reputation - minf(TycoonGame.MAX_REPUTATION, exc_rep + 55.0)) < 0.01 and g.xp == mini(TycoonGame.XP_FOR_MAX_LEVEL, exc_xp + 45) and g.quality_labels().size() == 3 and permanent_count == 3 and all_done_ok and no_start_left, "contrôles qualité : 3e contrôle validé → +500 €, +55 rép., +45 XP, 3 labels permanents affichés et aucun contrôle à démarrer")
	# Sauvegarde d'un contrôle actif avec progression et label permanent.
	_clean_saves()
	var gs := TycoonGame.new()
	gs.setup(351)
	gs.start_fresh(false)
	gs.start_quality_control("quality_welcome")
	for i in 3:
		gs._report_repair_operations(dev, 1.15, 1.0, "PhoneScreen")
	gs.claim_quality_control()
	gs.start_quality_control("quality_reliability")
	gs._report_repair_operations(dev, 1.15, 1.0, "PhoneScreen")
	check(gs.save_game(), "contrôles qualité : sauvegarde avec contrôle actif et label permanent")
	var saved_qc: Dictionary = gs._read_save_file(TycoonGame.save_path)
	check(int(saved_qc.get("save_version", 0)) == 2 and typeof(saved_qc.get("ops", {}).get("quality_control")) == TYPE_DICTIONARY, "contrôles qualité : état dans ops et SAVE_VERSION 2")
	var gs2 := TycoonGame.new()
	gs2.setup(352)
	var gs2_ok := gs2.load_game()
	check(gs2_ok and gs2.quality_active_id() == "quality_reliability" and int(gs2.quality_active_control().reviews) == 1 and int(gs2.quality_active_control().good_reviews) == 1 and gs2.quality_labels() == ["label_welcome"] and not gs2._loaded_with_changes, "contrôles qualité : chargement → contrôle actif (1 avis exigeant), label permanent restaurés sans réécriture")
	# Sauvegarde rétrocompatible : ancienne sauvegarde sans les clés de contrôles qualité.
	var old_data: Dictionary = gs._read_save_file(TycoonGame.save_path)
	var old_ops: Dictionary = old_data.get("ops", {})
	old_ops.erase("quality_control")
	old_ops.erase("quality_labels")
	old_data["ops"] = old_ops
	old_data["saved_at"] = Time.get_unix_time_from_system()
	var f_old := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	f_old.store_string(JSON.stringify(old_data))
	f_old.close()
	var gold := TycoonGame.new()
	gold.setup(353)
	var gold_ok := gold.load_game()
	check(gold_ok and gold.quality_active_id() == "" and gold.quality_labels().is_empty() and gold.quality_control_state().status == "none" and not gold._loaded_with_changes, "contrôles qualité : ancienne sauvegarde sans champs → aucun contrôle actif ni label, chargement propre rétrocompatible")
	# Champs mal typés / inconnus : nettoyage, filtrage et réécriture marquée.
	var bad_data: Dictionary = gs._read_save_file(TycoonGame.save_path)
	var bad_ops: Dictionary = bad_data.get("ops", {})
	bad_ops["quality_control"] = {"id": "quality_reliability", "reviews": -4, "good_reviews": "oups", "warranties": 1, "lost_customers": -2}
	bad_ops["quality_labels"] = ["label_welcome", "label_excellence", "label_inconnu", 7, "label_welcome"]
	bad_data["ops"] = bad_ops
	bad_data["saved_at"] = Time.get_unix_time_from_system()
	var f_bad := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	f_bad.store_string(JSON.stringify(bad_data))
	f_bad.close()
	var gbad := TycoonGame.new()
	gbad.setup(354)
	var bad_ok := gbad.load_game()
	check(bad_ok and gbad.quality_active_id() == "quality_reliability" and int(gbad.quality_active_control().reviews) == 0 and int(gbad.quality_active_control().good_reviews) == 0 and int(gbad.quality_active_control().warranties) == 1 and int(gbad.quality_active_control().lost_customers) == 0 and gbad.quality_labels() == ["label_welcome"] and gbad._loaded_with_changes, "contrôles qualité : compteurs négatifs ou mal typés nettoyés, labels inconnus/doublons ou hors enchaînement filtrés et réécriture marquée")
	check(gbad.save_game(), "contrôles qualité : sauvegarde après nettoyage")
	var gbad2 := TycoonGame.new()
	gbad2.setup(355)
	var bad2_ok := gbad2.load_game()
	check(bad2_ok and gbad2.quality_active_id() == "quality_reliability" and int(gbad2.quality_active_control().warranties) == 1 and gbad2.quality_labels() == ["label_welcome"] and not gbad2._loaded_with_changes, "contrôles qualité : état nettoyé conservé au rechargement suivant sans nouvelle réécriture")
	# Types invalides à la racine ops : repli propre.
	var wrong_data: Dictionary = gs._read_save_file(TycoonGame.save_path)
	var wrong_ops: Dictionary = wrong_data.get("ops", {})
	wrong_ops["quality_control"] = "oups"
	wrong_ops["quality_labels"] = "oups"
	wrong_data["ops"] = wrong_ops
	wrong_data["saved_at"] = Time.get_unix_time_from_system()
	var f_wrong := FileAccess.open(TycoonGame.save_path, FileAccess.WRITE)
	f_wrong.store_string(JSON.stringify(wrong_data))
	f_wrong.close()
	var gwrong := TycoonGame.new()
	gwrong.setup(356)
	var wrong_ok := gwrong.load_game()
	check(wrong_ok and gwrong.quality_active_id() == "" and gwrong.quality_labels().is_empty() and gwrong._loaded_with_changes, "contrôles qualité : champs ops mal typés → état vide par défaut et réécriture marquée")
	gwrong.free()
	gbad2.free()
	gbad.free()
	gold.free()
	gs2.free()
	gs.free()
	g.free()
	_clean_saves()

func _test_world_and_hud() -> void:
	print("[4] Monde 3D + HUD (headless)")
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
	root.add_child(hud)
	hud.setup(g, world)
	check(int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)) == 720 and int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)) == 1280 and int(ProjectSettings.get_setting("display/window/handheld/orientation", 0)) == 1, "format vertical : viewport 720×1280 et orientation portrait")
	var hud_step_pct := int(round(TycoonGame.PLAYER_LEVEL_SPEED_STEP * 100.0))
	var hud_max_pct := int(round(TycoonGame.PLAYER_LEVEL_SPEED_MAX * 100.0))
	g.level = 2
	g.xp = TycoonGame.XP_PER_LEVEL
	hud._refresh_top_bar()
	check(hud.level_label.text == "2" and hud.level_label.tooltip_text.contains("+%d %%" % hud_step_pct) and hud.level_label.tooltip_text.contains("%d / %d XP" % [g.xp_progress_in_level(), TycoonGame.XP_PER_LEVEL]) and hud.level_label.tooltip_text.contains("XP avant le niveau 3"), "HUD : niveau 2, bonus +%d %% et XP dans l'infobulle" % hud_step_pct)
	g.level = TycoonGame.PLAYER_LEVEL_MAX
	g.xp = TycoonGame.XP_PER_LEVEL * (TycoonGame.PLAYER_LEVEL_MAX - 1)
	hud._refresh_top_bar()
	check(hud.level_label.text == str(TycoonGame.PLAYER_LEVEL_MAX) and hud.level_label.tooltip_text.contains("Niveau maximum") and hud.level_label.tooltip_text.contains("+%d %%" % hud_max_pct) and hud.level_label.tooltip_text.contains("%d XP au total" % g.xp), "HUD : niveau maximum, bonus +%d %% et XP total dans l'infobulle" % hud_max_pct)
	g.level = 1
	g.xp = 0
	hud._refresh_top_bar()
	world.room_clicked.connect(hud.open_room)
	g.world_attached = true
	# Le serveur headless ouvre une fenêtre carrée : rapport 9:16 forcé pour tester le HUD en 720×1280.
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await process_frame
	hud.level_chip.mouse_entered.emit()
	check(hud.level_tip.visible and hud.level_tip_label.text == hud.level_label.tooltip_text and hud.level_tip_label.autowrap_mode != TextServer.AUTOWRAP_OFF and hud.level_tip.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.level_label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "HUD : survol du diamant → infobulle niveau intégrée, sans infobulle native")
	var hud_move := InputEventMouseMotion.new()
	hud_move.position = hud.level_chip.get_global_rect().get_center() - hud.level_chip.get_global_rect().position
	hud.level_chip.gui_input.emit(hud_move)
	await process_frame
	var hud_tip_rect := hud.level_tip.get_global_rect()
	var hud_top_rect := hud.top_bar.get_global_rect()
	check(hud.level_tip.visible and hud.level_tip_label.text == hud.level_label.tooltip_text and hud.level_tip_label.text.contains("XP avant le niveau 2") and hud_tip_rect.position.y >= hud_top_rect.end.y and hud_tip_rect.position.x >= hud_top_rect.position.x and hud_tip_rect.end.x <= hud_top_rect.end.x, "HUD : infobulle niveau sous la barre supérieure et sans débordement (y=%.0f, x=%.0f..%.0f)" % [hud_tip_rect.position.y, hud_tip_rect.position.x, hud_tip_rect.end.x])
	g.level = TycoonGame.PLAYER_LEVEL_MAX
	g.xp = TycoonGame.XP_PER_LEVEL * (TycoonGame.PLAYER_LEVEL_MAX - 1)
	hud._refresh_top_bar()
	check(hud.level_tip.visible and hud.level_tip_label.text == hud.level_label.tooltip_text and hud.level_tip_label.text.contains("Niveau maximum"), "HUD : infobulle niveau actualisée au niveau maximum")
	g.level = 1
	g.xp = 0
	hud._refresh_top_bar()
	hud._set_menu_open(true)
	var hud_hidden_by_menu := not hud.level_tip.visible
	hud._set_menu_open(false)
	check(hud_hidden_by_menu, "HUD : infobulle masquée à l'ouverture du menu")
	hud.level_chip.mouse_entered.emit()
	hud.level_chip.mouse_exited.emit()
	check(not hud.level_tip.visible, "HUD : infobulle masquée à la sortie du survol")
	var hud_bar_panels: Array = [hud.money_panel, hud.gauge_panel, hud.level_panel, hud.clock_panel]
	var hud_top_children_ok := true
	for ch in hud_bar_panels:
		var hr: Rect2 = (ch as Control).get_global_rect()
		if hr.size.x <= 0.0 or hr.size.y <= 0.0 or hr.position.x < hud_top_rect.position.x - 0.5 or hr.end.x > hud_top_rect.end.x + 0.5 or hr.position.y < hud_top_rect.position.y - 0.5 or hr.end.y > hud_top_rect.end.y + 0.5:
			hud_top_children_ok = false
	check(hud_top_children_ok, "HUD : barre supérieure sans débordement en format vertical 720×1280")
	var hud_bar_row: Node = hud.top_bar.get_child(0)
	var hud_right_col: Node = hud_bar_row.get_node_or_null("PetTopRight")
	check(hud_bar_row.get_child_count() == 3 and hud_right_col != null and hud_right_col.get_child_count() == 2 and hud.money_panel.get_parent() == hud_bar_row and hud.gauge_panel.get_parent() == hud_bar_row and hud.level_panel.get_parent() == hud_right_col and hud.clock_panel.get_parent() == hud_right_col, "HUD : barre PET en 3 colonnes (argent, éclair/goutte, diamant + horloge)")
	var hud_bar_keys_ok := true
	for bar_key in ["pet_bar_money", "pet_bar_balance", "pet_bar_energy", "prison_people", "pet_bar_gems", "pet_bar_sleep", "pet_bar_info", "pet_bar_plus"]:
		if ApkAssetLibrary.sprite_texture(bar_key) == null:
			hud_bar_keys_ok = false
	var bar_export_cfg := FileAccess.get_file_as_string("res://export_presets.cfg")
	var hud_bar_export_ok := bar_export_cfg.contains("icon_money.png") and bar_export_cfg.contains("icon_balance.png") and bar_export_cfg.contains("icon_energy.png") and not bar_export_cfg.contains("icon_water.png") and bar_export_cfg.contains("icon_people.png") and bar_export_cfg.contains("icon_gems.png") and bar_export_cfg.contains("icon_sleep.png") and bar_export_cfg.contains("icon_information.png") and bar_export_cfg.contains("icon_plus__s1206.png")
	check(hud_bar_keys_ok and hud_bar_export_ok, "HUD : 7 sprites de barre PET + l'icône personnes (clients) chargés et inclus dans l'export")
	check(hud.money_panel.gui_input.is_connected(Callable(hud, "_on_money_panel_input")) and hud.plus_rep_btn.pressed.get_connections().size() == 1 and hud.plus_clients_btn.pressed.get_connections().size() == 1 and hud.plus_level_btn.pressed.get_connections().size() == 1 and hud.info_button.pressed.is_connected(Callable(hud, "_toggle_help_popup")) and hud.money_panel.mouse_filter == Control.MOUSE_FILTER_STOP and hud.gauge_panel.mouse_filter == Control.MOUSE_FILTER_STOP and hud.level_panel.mouse_filter == Control.MOUSE_FILTER_STOP and hud.clock_panel.mouse_filter == Control.MOUSE_FILTER_STOP and hud.plus_rep_btn != null and hud.plus_clients_btn != null and hud.plus_level_btn != null and hud.info_button != null, "HUD : panneaux et boutons « + » / « i » interactifs")
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	await process_frame
	hud._on_money_panel_pressed()
	await process_frame
	var hud_bar_money_ok: bool = hud.menu_open and hud.active_tab == "shop" and hud.menu_panel.visible and hud.menu_panel.offset_top >= 100.0 and hud.top_bar.visible
	hud._set_menu_open(false)
	check(hud_bar_money_ok, "HUD : clic sur le panneau argent → menu AMÉLIORATIONS onglet BOUTIQUE sous la barre")
	for bar_tab_expect in [[hud.plus_rep_btn, "employees"], [hud.plus_clients_btn, "shop"], [hud.plus_level_btn, "training"]]:
		hud._set_menu_open(false)
		(bar_tab_expect[0] as Button).pressed.emit()
		await process_frame
		check(hud.menu_open and hud.active_tab == str(bar_tab_expect[1]) and hud.menu_panel.visible and hud.top_bar.visible, "HUD : bouton « + » ouvre l'onglet %s sous la barre" % str(bar_tab_expect[1]).to_upper())
	hud._set_menu_open(false)
	await process_frame
	hud._set_menu_open(true)
	await process_frame
	hud._toggle_help_popup()
	await process_frame
	check(hud.help_popup.visible and not hud.menu_open and not hud.menu_panel.visible and hud.top_bar.visible, "HUD : « i » pendant le menu ouvert ferme le menu et affiche l'aide")
	hud._toggle_help_popup()
	hud._toggle_help_popup()
	var hud_help_open: bool = hud.help_popup != null and hud.help_popup.visible
	hud._set_menu_open(true)
	var hud_help_hidden_by_menu: bool = not hud.help_popup.visible
	hud._set_menu_open(false)
	hud._toggle_help_popup()
	var hud_help_esc := InputEventKey.new()
	hud_help_esc.keycode = KEY_ESCAPE
	hud_help_esc.pressed = true
	hud._unhandled_input(hud_help_esc)
	check(hud_help_open and hud_help_hidden_by_menu, "HUD : panneau d'aide repliable ouvert par « i » et masqué à l'ouverture du menu")
	check(not hud.help_popup.visible and not hud.room_panel.visible, "HUD : Échap ferme le panneau d'aide")
	check(hud.find_child("PlacementBar", true, false) == null and hud.find_child("LeftColumn", true, false) == null and hud.find_child("BottomDock", true, false) == null and hud.find_child("MenuButton", true, false) == null and hud.find_child("HeaderActions", true, false) == null and hud.find_child("HeaderResources", true, false) == null and hud.find_child("StatsCard", true, false) == null, "HUD : rien d'autre de permanent (ni colonne gauche, ni dock, ni bouton menu, ni en-tête)")
	# Seule la barre supérieure (et l'infobulle de survol masquée) reste affichée au repos.
	var bar_permanent_ok := hud.top_bar.visible
	var bar_allowed_nodes: Array = [hud.top_bar, hud.level_tip, hud.tutorial_layer, hud.toast_box, hud.menu_panel, hud.room_panel, hud.daily_popup, hud.offline_popup, hud.help_popup, hud.confirm_panel]
	for ch in hud.root.get_children():
		if ch is Control and not bar_allowed_nodes.has(ch) and (ch as Control).visible:
			bar_permanent_ok = false
			print("  nœud permanent inattendu : ", ch.name)
	check(bar_permanent_ok and not hud.menu_panel.visible and not hud.room_panel.visible and not hud.daily_popup.visible and not hud.offline_popup.visible and not hud.help_popup.visible and not hud.level_tip.visible, "HUD : seule la barre supérieure est affichée en permanence au repos")
	# Panneau d'aide : vitesse, boost, cadeau, vue atelier.
	hud._toggle_help_popup()
	await process_frame
	check(hud.help_popup.visible and hud.speed_buttons.size() == 3 and hud.help_popup.is_ancestor_of(hud.speed_buttons[1]) and hud.boost_button != null and hud.help_popup.is_ancestor_of(hud.boost_button) and hud.daily_button != null and hud.help_popup.is_ancestor_of(hud.daily_button) and hud.help_popup.is_ancestor_of(hud.daily_badge) and hud.home_btn != null and hud.help_popup.is_ancestor_of(hud.home_btn), "HUD : panneau d'aide contient vitesse ×1/×2/×4, boost, cadeau et vue atelier")
	hud._toggle_help_popup()
	check(not hud.help_popup.visible, "HUD : le bouton « i » referme le panneau d'aide")
	check(GameHUD.TABS.size() == 7 and not hud.tab_buttons.has("placement") and hud.tab_buttons.has("shop") and hud.tab_buttons.has("system"), "HUD : menu à 7 onglets sans PLACER")
	var system_has_grid_row := false
	for sys_row in g.get_menu_rows("system"):
		if typeof(sys_row) == TYPE_DICTIONARY and str((sys_row as Dictionary).get("key", "")) == "system_grid_debug":
			system_has_grid_row = true
	check(not system_has_grid_row, "HUD : aucune option Grille logique dans le menu SYSTÈME (debug F9 uniquement)")
	hud._set_menu_open(true)
	var bar_stays_by_menu: bool = hud.top_bar.visible and hud.menu_panel.visible
	hud._set_menu_open(false)
	check(bar_stays_by_menu and hud.top_bar.visible, "HUD : barre supérieure toujours visible menu ouvert puis fermé")
	hud.open_room("main_workshop")
	await process_frame
	var bar_stays_by_room: bool = hud.top_bar.visible
	hud._close_room_panel()
	await process_frame
	check(bar_stays_by_room and hud.top_bar.visible, "HUD : barre supérieure visible pendant l'inspection d'une pièce puis après")
	var bar_tab_before := hud.active_tab
	hud._switch_tab("placement")
	check(hud.active_tab == bar_tab_before and hud.active_tab != "placement" and g.get_menu_rows("placement").is_empty(), "HUD : onglet et catalogue de placement grille inaccessibles au joueur")
	hud._open_daily_popup()
	await process_frame
	var bar_help_closed_by_daily: bool = hud.daily_popup != null and hud.daily_popup.visible and not hud.help_popup.visible and hud.top_bar.visible
	hud._close_daily_popup()
	await process_frame
	check(bar_help_closed_by_daily and not hud.daily_popup.visible and hud.top_bar.visible, "HUD : popup cadeau ferme l'aide et laisse la barre visible")
	# Revenu du jour : gains positifs, achats négatifs, remise à zéro au changement de jour.
	g.day_income = 0.0
	g.day_income_day = g._today_number()
	g._add_money_no_notify(120.0)
	var bar_income_gain: float = g.day_income
	g._add_money_no_notify(-45.0)
	var bar_income_net: float = g.day_income
	g._add_money_no_notify(-200.0)
	var bar_income_neg: float = g.day_income
	hud._refresh_top_bar()
	var bar_income_txt_neg: String = hud.income_label.text
	var bar_income_col_neg: Color = hud.income_label.get_theme_color("font_color")
	g.day_income_day = g._today_number() - 1
	g._add_money_no_notify(3.0)
	var bar_income_reset: float = g.day_income
	hud._refresh_top_bar()
	var bar_income_txt_pos: String = hud.income_label.text
	check(is_equal_approx(bar_income_gain, 120.0) and is_equal_approx(bar_income_net, 75.0) and is_equal_approx(bar_income_neg, -125.0) and bar_income_txt_neg == "-125" and bar_income_col_neg != GameHUD.C_BAR_INCOME, "HUD : revenu du jour = gains − achats (net %.0f, négatif affiché « %s »)" % [bar_income_net, bar_income_txt_neg])
	check(is_equal_approx(bar_income_reset, 3.0) and bar_income_txt_pos == "+3", "HUD : revenu du jour remis à zéro au changement de jour (affiché « %s »)" % bar_income_txt_pos)
	g.day_income = 42.0
	g.day_income_day = g._today_number() - 1
	hud._refresh_top_bar()
	check(is_zero_approx(g.day_income) and hud.income_label.text == "+0", "HUD : revenu du jour remis à zéro au premier rafraîchissement après minuit (affiché « %s »)" % hud.income_label.text)
	g.day_income = 0.0
	g.day_income_day = g._today_number()
	hud._refresh_top_bar()
	check(hud.income_label.text == "+0" and hud.money_label.text == g.fmt_money(g.money).trim_suffix(" €") and not hud.money_label.text.ends_with("€") and hud.rep_label.text == str(int(round(g.reputation))) and hud.clients_label.text == str(g.customers.size()) and hud.clock_label.text.length() == 5 and hud.clock_label.text[2] == ":", "HUD : textes de la barre (argent %s, revenu %s, réputation %s, clients %s, niveau %s, horloge %s)" % [hud.money_label.text, hud.income_label.text, hud.rep_label.text, hud.clients_label.text, hud.level_label.text, hud.clock_label.text])
	var bar_clients_before := hud.clients_label.text
	var bar_probe_cust := {"id": "cust_bar_hud", "name": "Sonde", "arrived": true, "is_in_intake": false, "intake_complete": false, "checkout_pending": false, "checkout_ready": false, "checkout_timer": 0.0, "arrival_timer": 0.0, "device_ids": [], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0, "need_id": "seat", "place": {"kind": "queue", "index": 0}}
	g.customers.append(bar_probe_cust)
	var bar_clients_expected := str(g.customers.size())
	hud._process(0.25)
	var bar_clients_after := hud.clients_label.text
	var bar_clients_tip := hud.clients_label.tooltip_text
	g.customers.erase(bar_probe_cust)
	hud._refresh_top_bar()
	check(bar_clients_after == bar_clients_expected and bar_clients_after != bar_clients_before and bar_clients_tip.contains("dans l'atelier") and bar_clients_tip.contains("en file d'attente") and bar_clients_tip.contains("Satisfaction des clients"), "HUD : nombre de clients mis à jour en direct (%s → %s) avec file d'attente et satisfaction en infobulle" % [bar_clients_before, bar_clients_after])
	var exterior_obstacle := false
	for node in world.exterior_root.find_children("*", "Node3D", true, false):
		if node.is_in_group(GridManager.GRID_OBSTACLE_GROUP):
			var op: Vector3 = (node as Node3D).global_position
			# Les deux pots de la porte (parvis) sont les seuls obstacles extérieurs d'origine.
			if op.z < -6.5 or op.x < -7.5 or op.x > 10.5:
				exterior_obstacle = true
	check(not exterior_obstacle, "décor extérieur de la promenade : aucun obstacle dans grid_obstacles")
	check(world.cam != null and world.world_env != null, "caméra et environnement créés")
	check(world.cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "caméra isométrique orthographique")
	var cam_off: Vector3 = world.cam.position - world.cam_target
	check(absf(cam_off.x + cam_off.z) < 0.01 and absf(cam_off.x - cam_off.y) < 0.01, "axe caméra isométrique 45°/35,26° (%.2f, %.2f, %.2f)" % [cam_off.x, cam_off.y, cam_off.z])
	world.focus_camera_on(Vector3.ZERO, 0.001)
	check(is_equal_approx(world.cam_zoom_target, ShopWorld.CAM_ZOOM_MIN), "zoom caméra borné au minimum (%.2f)" % world.cam_zoom_target)
	world.focus_camera_on(Vector3.ZERO, 99.0)
	check(is_equal_approx(world.cam_zoom_target, ShopWorld.CAM_ZOOM_MAX), "zoom caméra borné au maximum (%.2f)" % world.cam_zoom_target)
	world.reset_camera()
	var probe_char := CharacterVisual.new("customer", 7, false)
	check(probe_char.rig != null and probe_char.head_root != null and probe_char.arm_pivots.size() == 2 and probe_char.leg_pivots.size() == 2 and probe_char._eye_roots.size() == 2, "personnage chibi complet (rig, tête, membres, yeux)")
	probe_char.animate(0.016, false, false, true)
	for i in 30:
		probe_char.animate(0.016, false, false, true)
	var seated_leg: float = probe_char.leg_pivots[0].rotation.x
	probe_char.animate(0.016, true, false, false)
	var leg_jump: float = absf(probe_char.leg_pivots[0].rotation.x - seated_leg)
	check(leg_jump < 0.45, "transition assis → marche progressive (saut de jambe %.2f rad)" % leg_jump)
	probe_char.free()
	var styles_ok := true
	var style_specs := [["manager", 3, false], ["tech", 11, false], ["tech", 22, true], ["cashier", 71, true], ["customer", 20, false], ["pedestrian", 33, true]]
	for cs in style_specs:
		var ch := CharacterVisual.new(str(cs[0]), int(cs[1]), bool(cs[2]))
		if ch.rig == null or ch.head_root == null or ch.head_root.get_child_count() < 5 or ch.arm_pivots.size() != 2 or ch.leg_pivots.size() != 2 or ch._eye_roots.size() != 2:
			styles_ok = false
		# Modèle GLB APK présent pour chaque style et orienté vers l'avant du jeu (-Z)
		# après l'animation (garde-fou contre un double demi-tour).
		if not ch.uses_apk_model() or ch.apk_model.get_child_count() < 1 or ch.apk_pose_mat == null:
			styles_ok = false
		else:
			# Le shader de pose doit plier les jambes en position assise.
			for i in 20:
				ch.animate(0.05, false, false, true)
			if float(ch.apk_pose_mat.get_shader_parameter("hip_left")) < 0.8:
				styles_ok = false
			# Les pièces de bras doivent porter leur masque UV2 (rotation en bloc, pas de déchirure).
			if float(ch.apk_pose_mat.get_shader_parameter("uv2_mask")) < 0.5:
				styles_ok = false
			var arm_mesh_ok := false
			for mi in ch.apk_model.find_children("*", "MeshInstance3D", true, false):
				var arm_mesh := (mi as MeshInstance3D).mesh
				if arm_mesh == null or arm_mesh.get_surface_count() == 0:
					continue
				var arm_uv2 = arm_mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
				if arm_uv2 == null:
					continue
				var arm_verts := 0
				for uv in (arm_uv2 as PackedVector2Array):
					if uv.x > 0.5 or uv.y > 0.5:
						arm_verts += 1
				if arm_verts >= 20:
					arm_mesh_ok = true
			if not arm_mesh_ok:
				styles_ok = false
			ch.animate(0.016, false, false, false)
			var glb := ch.apk_model.get_child(0) as Node3D
			if glb == null:
				styles_ok = false
			else:
				var forward: Vector3 = (ch.apk_model.transform.basis * glb.transform.basis) * Vector3(0, 0, 1)
				if forward.z > -0.9:
					styles_ok = false
		ch.free()
	# Masque UV2 des pièces de bras sur les 29 modèles GLB de rôle : au moins 20 sommets
	# par bras, autant à droite qu'à gauche, et des sommets de buste hors masque.
	var arm_models := {}
	for role_key in ApkAssetLibrary.CHARACTERS.keys():
		for model_name in ApkAssetLibrary.CHARACTERS[role_key]:
			arm_models[str(model_name)] = true
	for model_name in arm_models.keys():
		var mw := ApkAssetLibrary.fitted_model(str(model_name), 0.0, 0.0, 1.8, 180.0)
		if mw == null:
			styles_ok = false
			continue
		var arm_ok := false
		for mi in mw.find_children("*", "MeshInstance3D", true, false):
			var src_mesh := (mi as MeshInstance3D).mesh
			var weighted := ApkAssetLibrary.arm_weighted_mesh(src_mesh)
			if weighted == null or weighted.get_surface_count() == 0:
				continue
			var mask = weighted.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
			if mask == null:
				continue
			var right_n := 0
			var left_n := 0
			var body_n := 0
			for uv in (mask as PackedVector2Array):
				if uv.x > 0.5:
					right_n += 1
				elif uv.y > 0.5:
					left_n += 1
				else:
					body_n += 1
			if right_n >= 20 and left_n >= 20 and right_n == left_n and body_n >= 20:
				arm_ok = true
		if not arm_ok:
			styles_ok = false
		mw.free()
	check(styles_ok, "personnages complets pour chaque style (gérant, technicien H/F, caissier, client, piéton) et masque de bras UV2 des 29 modèles")
	# Réutilisation multi-jeux : chaque modèle préfixé "jeu:nom" cité dans les scripts se charge,
	# avec au moins un GLB de TV Empire, Hotel Empire, Idle Police et Police Chief.
	var reused_ok := true
	var reused_by_game := {}
	var rx := RegEx.new()
	rx.compile("\"(tv|hotel|police|chief|empire|lumber|prison):([A-Za-z0-9_-]+)\"")
	for src_path in ["res://scripts/shop_world.gd", "res://scripts/apk_asset_library.gd"]:
		var src_text := FileAccess.get_file_as_string(src_path)
		for m in rx.search_all(src_text):
			var game_key := m.get_string(1)
			if game_key == "empire" or game_key == "lumber" or game_key == "prison":
				continue
			var model_key := game_key + ":" + m.get_string(2)
			if reused_by_game.has(model_key):
				continue
			reused_by_game[model_key] = true
			var mw := ApkAssetLibrary.fitted_model(model_key, 0.0, 0.0, 1.6, 0.0)
			if mw == null:
				reused_ok = false
			else:
				var msz := ApkAssetLibrary.model_bounds(mw)
				if msz.x < 0.01 or msz.y < 0.01 or msz.z < 0.01:
					reused_ok = false
				mw.free()
	var expected_models := {"hotel": 15, "police": 11, "tv": 7, "chief": 1}
	for gk in expected_models.keys():
		var game_count := 0
		for k in reused_by_game.keys():
			if str(k).begins_with(str(gk) + ":"):
				game_count += 1
		if game_count != int(expected_models[gk]) or not reused_by_game.has("hotel:hq_construction_coffeemaker"):
			reused_ok = false
	if reused_by_game.size() != 34:
		reused_ok = false
	check(reused_ok, "modèles multi-jeux : les %d GLB TV Empire, Hotel Empire, Idle Police et Police Chief référencés se chargent" % reused_by_game.size())
	check(ApkAssetLibrary.boxed_model("hotl:hq_management_desk", 1.0, 1.0, 1.0, 0.0) == null and ApkAssetLibrary.boxed_model("tv:modele_absent", 1.0, 1.0, 1.0, 0.0) == null, "préfixe de jeu inconnu ou modèle absent : refusé sans repli silencieux vers Prison")
	var sprites_ok := true
	for key in ApkAssetLibrary.ICONS.keys():
		var t := ApkAssetLibrary.icon_texture(str(key))
		if t == null or t.get_width() < 8 or t.get_height() < 8:
			sprites_ok = false
	for key in ApkAssetLibrary.SPRITES.keys():
		var t := ApkAssetLibrary.sprite_texture(str(key))
		if t == null or t.get_width() < 8 or t.get_height() < 8:
			sprites_ok = false
	for rid in ["main_workshop", "reception", "storage", "laboratory", "office", "premium_lab", "showroom", "break_room", "parking_part_1", "parking_part_2", "delivery_zone"]:
		if ApkAssetLibrary.icon_texture(ApkAssetLibrary.room_icon_key(rid)) == null:
			sprites_ok = false
	check(sprites_ok, "icônes multi-jeux : %d clés ICONS, %d SPRITES et les 11 pictogrammes de pièce sont chargés" % [ApkAssetLibrary.ICONS.size(), ApkAssetLibrary.SPRITES.size()])
	var lab_ok := true
	for bid in ["bench_7", "bench_8", "bench_9", "bench_10", "bench_11", "bench_12"]:
		var sd: Dictionary = g.slot_def(bid)
		var rd: Dictionary = g.room_def(str(sd.gating_room))
		if absf(sd.pos.x - float(rd.pos.x)) > 6.2 or absf(sd.pos.y - float(rd.pos.y)) > 3.3:
			lab_ok = false
	for pair in [["bench_7", "bench_8"], ["bench_7", "bench_9"], ["bench_8", "bench_10"], ["bench_9", "bench_10"], ["bench_7", "bench_10"], ["bench_8", "bench_9"], ["bench_11", "bench_12"]]:
		var a: Dictionary = g.slot_def(pair[0])
		var b: Dictionary = g.slot_def(pair[1])
		if a.pos.distance_to(b.pos) < 2.25:
			lab_ok = false
	check(lab_ok, "établis 7 à 12 dans leur pièce et espacés (Laboratoire, Salle premium)")
	var plan_ok := true
	var interior_cells := {}
	var exterior_cells := {}
	for room in g.c.rooms:
		var rp: Vector2 = room.pos
		var ix := roundi(rp.x / 14.0)
		var iz := roundi(rp.y / 8.0)
		if absf(rp.x - float(ix) * 14.0) > 0.001 or absf(rp.y - float(iz) * 8.0) > 0.001:
			plan_ok = false
		var cell := Vector2i(ix, iz)
		if bool(room.exterior):
			if exterior_cells.has(cell) or ix >= 0:
				plan_ok = false
			exterior_cells[cell] = true
		else:
			if interior_cells.has(cell) or (ix != 0 and ix != 1) or iz < 0 or iz > 3:
				plan_ok = false
			interior_cells[cell] = true
	for ix in 2:
		for iz in 4:
			if not interior_cells.has(Vector2i(ix, iz)):
				plan_ok = false
	if exterior_cells.size() != 3 or not exterior_cells.has(Vector2i(-2, 0)) or not exterior_cells.has(Vector2i(-1, 0)) or not exterior_cells.has(Vector2i(-1, 1)):
		plan_ok = false
	check(plan_ok, "plan du complexe : 8 pièces intérieures jointives en 2×4 et 3 parcelles collées au flanc ouest (trame 14 × 8)")
	var slots_ok := true
	for bi in range(1, 13):
		var bd: Dictionary = g.slot_def("bench_%d" % bi)
		var brd: Dictionary = g.room_def(str(bd.gating_room))
		if absf(bd.pos.x - float(brd.pos.x)) > 6.2 or absf(bd.pos.y - float(brd.pos.y)) > 3.3:
			slots_ok = false
	check(slots_ok, "établis 1 à 12 dans leur pièce (trame du complexe)")
	var furn_ok := true
	var item_sizes := {"table": Vector2(1.1, 0.72), "monitor": Vector2(1.0, 0.62), "machine": Vector2(0.85, 0.6), "bench": Vector2(1.2, 0.65), "plant": Vector2(0.84, 0.84)}
	for rid in ["laboratory", "premium_lab"]:
		var rr: Dictionary = g.room_def(rid)
		for it in g.room_build_items(rid):
			var sz: Vector2 = item_sizes.get(str(it.type), Vector2(0.8, 0.8)) * Vector2(float(it.scale.x), float(it.scale.z))
			var lx := float(it.local.x)
			var lz := float(it.local.y)
			if absf(lx) + sz.x * 0.5 > 6.6 or absf(lz) + sz.y * 0.5 > 3.6:
				furn_ok = false
			var frect := Rect2(lx - sz.x * 0.5, lz - sz.y * 0.5, sz.x, sz.y)
			for sid in rr.slots:
				var sd: Dictionary = g.slot_def(str(sid))
				var bx := float(sd.pos.x) - float(rr.pos.x)
				var bz := float(sd.pos.y) - float(rr.pos.y)
				if frect.intersects(Rect2(bx - 0.79, bz - 0.41, 1.58, 0.85)):
					furn_ok = false
	check(furn_ok, "mobilier du Laboratoire et de la Salle premium dans les murs et sans chevauchement avec les établis")
	check(world.bench_visuals.size() == 1 and world.bench_visuals.has("bench_1"), "1 établi visuel (bench_1)")
	check(world.workers.has("free_agent"), "gérant gratuit présent dans le monde")
	world._process(0.2)
	var free_node: CharacterVisual = world.workers.get("free_agent")
	check(free_node != null and absf(angle_difference(free_node.rotation.y, PI)) < 0.05, "gérant tourné vers l'établi 1")
	# Traversée de la porte centrale : plusieurs cibles, pas de temps et vitesses variés.
	var walker := CharacterVisual.new("customer", 31, false)
	root.add_child(walker)
	var door_cases := [
		[Vector3(3.4, 0.0, GameContent.SPAWN_OUTSIDE.z), Vector3(-5.82, 0.0, -2.5), 1.0 / 60.0, 3.55, 900, "siège ouest, 60 i/s"],
		[Vector3(-2.0, 0.0, GameContent.SPAWN_OUTSIDE.z), Vector3(-4.8, 0.0, 3.24), 0.1, 3.55, 200, "siège nord, pas 0,1 s"],
		[Vector3(2.5, 0.0, GameContent.SPAWN_OUTSIDE.z), Vector3(1.18, 0.0, -3.44), 0.4, 3.55, 80, "file d'attente, pas 0,4 s"],
		[Vector3(-1.5, 0.0, GameContent.SPAWN_OUTSIDE.z), Vector3(-5.82, 0.0, -1.65), 1.0 / 60.0, 3.55 * 4.0, 900, "vitesse ×4"],
	]
	for dc in door_cases:
		walker.global_position = dc[0]
		var ok_door := _walk_to(world, walker, dc[1], float(dc[2]), float(dc[3]), int(dc[4]))
		check(ok_door, "client entrant : porte centrale traversée sans oscillation (%s)" % str(dc[5]))
	walker.global_position = Vector3(-5.82, 0.0, -2.5)
	check(_walk_to(world, walker, GameContent.LOBBY_POINT, 1.0 / 60.0, 3.75, 900), "client sortant : retraverse la porte centrale jusqu'au hall")
	walker.global_position = Vector3(-4.8, 0.0, 3.24)
	check(_walk_to(world, walker, GameContent.LOBBY_POINT, 0.1, 3.75, 200), "client sortant du rang nord : retraverse la porte (pas 0,1 s)")
	# Orientation réelle via _process_customers : un client au comptoir fait face au caissier.
	var face_cust := {"id": "cust_face_probe", "name": "Sonde", "arrived": true, "is_in_intake": true, "intake_complete": false, "checkout_pending": false, "device_ids": [], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0, "place": {"kind": "seat", "index": 0}}
	g.customers.append(face_cust)
	var face_entry: Dictionary = world._ensure_customer_visual(face_cust, true)
	face_entry.entered = true
	face_entry.node.global_position = GameContent.COUNTER_FRONT
	face_entry.node.rotation.y = 0.0
	for i in 70:
		world._process_customers(1.0 / 60.0)
	var face_real_ok: bool = absf(angle_difference(face_entry.node.rotation.y, PI)) < 0.05
	g.customers.pop_back()
	world.customer_vis.erase("cust_face_probe")
	g.set_customer_at_counter("cust_face_probe", false)
	face_entry.node.queue_free()
	check(face_real_ok, "client au comptoir (_process_customers) : orientation réelle vers le caissier (PI)")
	walker.queue_free()
	check(is_equal_approx(world.customer_facing_yaw(false, 0), PI) and is_equal_approx(world.customer_facing_yaw(true, 0), -PI * 0.5) and is_equal_approx(world.customer_facing_yaw(true, 8), 0.0), "orientation client : face au comptoir (PI), sièges ouest (-PI/2), sièges nord (0)")
	# Établi : la lampe respire et le voyant doré pulse.
	var bench_probe := BenchVisual.new("Sonde")
	root.add_child(bench_probe)
	var bench_tools := bench_probe.get_node_or_null("BenchToolsApk") as Node3D
	check(bench_tools != null and bench_tools.get_meta("apk_source", "") == "P07_workshop_lab_tools_lvl_05" and bench_probe.device_slot != null, "établi : outils APK sur le panneau et emplacement d'appareil conservé")
	var saved_tools_scene: Variant = ApkAssetLibrary._scene_cache.get("P07_workshop_lab_tools_lvl_05")
	ApkAssetLibrary._scene_cache["P07_workshop_lab_tools_lvl_05"] = null
	var bench_fallback := BenchVisual.new("Repli")
	check(bench_fallback.get_node_or_null("BenchToolsFallback") != null and bench_fallback.device_slot != null, "établi : repli des outils si le modèle APK manque")
	bench_fallback.free()
	ApkAssetLibrary._scene_cache["P07_workshop_lab_tools_lvl_05"] = saved_tools_scene
	bench_probe.set_state(true, false)
	var lamp0: float = bench_probe.lamp_mat.emission_energy_multiplier
	bench_probe._process(0.3)
	var lamp1: float = bench_probe.lamp_mat.emission_energy_multiplier
	bench_probe.set_state(false, true)
	var led0: float = bench_probe.led_mat.emission_energy_multiplier
	bench_probe._process(0.37)
	var led1: float = bench_probe.led_mat.emission_energy_multiplier
	check(lamp0 > 2.0 and absf(lamp1 - lamp0) > 0.01 and led0 > 1.0 and absf(led1 - led0) > 0.01, "établi animé : lampe qui respire et voyant doré qui pulse")
	bench_probe.queue_free()
	# Les modèles manquants doivent conserver les décors de la promenade.
	var saved_park_bench: Variant = ApkAssetLibrary._scene_cache.get("hotel:h1_exterior_bench")
	ApkAssetLibrary._scene_cache["hotel:h1_exterior_bench"] = null
	world._make_bench(Vector3(40.0, 0.0, 30.0))
	var fallback_park_bench := world.exterior_root.get_child(world.exterior_root.get_child_count() - 1) as Node3D
	check(fallback_park_bench != null and fallback_park_bench.position == Vector3(40.0, 0.0, 30.0) and fallback_park_bench.get_child_count() > 1 and fallback_park_bench.find_child("ApkModel", true, false) == null, "promenade : banc procédural si le modèle APK manque")
	fallback_park_bench.free()
	ApkAssetLibrary._scene_cache["hotel:h1_exterior_bench"] = saved_park_bench
	var saved_park_tree: Variant = ApkAssetLibrary._scene_cache.get("tv:tv_channel01_exterior_tree_01")
	ApkAssetLibrary._scene_cache["tv:tv_channel01_exterior_tree_01"] = null
	var fallback_park_tree := world._make_rounded_tree(Vector3(40.0, 0.0, 30.0), 1.0, 0)
	check(fallback_park_tree != null and fallback_park_tree.get_child_count() > 0 and fallback_park_tree.find_child("ApkModel", true, false) == null, "promenade : arbre de repli si le modèle APK manque")
	fallback_park_tree.free()
	ApkAssetLibrary._scene_cache["tv:tv_channel01_exterior_tree_01"] = saved_park_tree
	# Carte épurée : socle unique, parvis, arbres APK rares ; aucune rue, aucun trafic.
	var clean_exterior := true
	for ext_node in world.exterior_root.find_children("*", "Node3D", true, false):
		if ext_node is CharacterVisual:
			clean_exterior = false
		for banned_prefix in ["Traffic", "Pedestrian", "MapGround", "MapGreenery", "MapStreet", "MapSkyline"]:
			if str(ext_node.name).begins_with(banned_prefix):
				clean_exterior = false
	var apk_trees := 0
	for node in world.exterior_root.find_children("*", "Node3D", true, false):
		if str(node.get_meta("apk_source", "")).begins_with("tv:tv_channel01_exterior_tree"):
			apk_trees += 1
	check(clean_exterior and world.exterior_root.get_node_or_null("MapBoard") != null and world.exterior_root.get_node_or_null("MapLawn") != null and apk_trees >= 6, "carte épurée : socle unique, pelouse et %d arbres APK, sans rue, trafic, piéton ni skyline" % apk_trees)
	check(world.room_nodes.has("storage") and world.room_nodes.has("parking_part_1"), "pièces construites (%d)" % world.room_nodes.size())
	var locked_root := world.room_nodes.get("storage") as Node3D
	var locked_mark := locked_root.find_child("LockedFloorMarking", true, false) as Node3D if locked_root != null else null
	var locked_mat := locked_mark.find_child("LockedFloorMat", true, false) as MeshInstance3D if locked_mark != null else null
	var locked_mat_ov := locked_mat.material_override as StandardMaterial3D if locked_mat != null else null
	var locked_panel := locked_mark.find_child("LockedFloorPanel", true, false) as MeshInstance3D if locked_mark != null else null
	var locked_panel_ov := locked_panel.material_override as StandardMaterial3D if locked_panel != null else null
	var locked_picto := locked_mark.find_child("LockedFloorPicto", true, false) if locked_mark != null else null
	var locked_plate := locked_mark.find_child("LockedFloorPictoPlate", true, false) if locked_mark != null else null
	var locked_lbl := locked_mark.find_child("LockedFloorNameLabel", true, false) as Label3D if locked_mark != null else null
	var locked_corners := locked_mark.find_child("LockedCornerFrame", true, false) as Node3D if locked_mark != null else null
	check(locked_root != null and locked_root.find_child("LockIcon", true, false) == null and not world.floor_markings.has("storage") and locked_mark != null and locked_mat != null and locked_mat_ov != null and locked_mat_ov.albedo_color.a < 0.9 and locked_mat.position.y > 0.1 and locked_panel != null and locked_panel_ov != null and locked_panel_ov.albedo_color.a < 0.9 and locked_picto is MeshInstance3D and locked_plate is MeshInstance3D and locked_lbl != null and locked_lbl.text == "RÉSERVE" and locked_corners != null and locked_corners.get_child_count() == 8, "pièce non débloquée PET : coque claire sans cadenas flottant, sol bleu nuit translucide, panneau turquoise à coins blancs, pictogramme sur plaque et nom RÉSERVE peints au sol")
	var lot_root := world.room_nodes.get("parking_part_1") as Node3D
	var lot_mark := lot_root.find_child("LockedFloorMarking", true, false) as Node3D if lot_root != null else null
	var lot_lbl := lot_mark.find_child("LockedFloorNameLabel", true, false) as Label3D if lot_mark != null else null
	var lot_picto := lot_mark.find_child("LockedFloorPicto", true, false) if lot_mark != null else null
	check(lot_root != null and lot_mark != null and not world.floor_markings.has("parking_part_1") and lot_picto is MeshInstance3D and lot_lbl != null and lot_lbl.text == "PARKING — PARTIE 1", "parcelle extérieure non débloquée PET : marquage bleu nuit hors floor_markings, pictogramme P et nom PARKING — PARTIE 1 peints au sol")
	var delivery_root := world.room_nodes.get("delivery_zone") as Node3D
	var recv_root := world.room_nodes.get("reception") as Node3D
	var recv_mark := recv_root.find_child("LockedFloorMarking", true, false) as Node3D if recv_root != null else null
	var recv_panel := recv_mark.find_child("LockedFloorPanel", true, false) as MeshInstance3D if recv_mark != null else null
	var recv_plate := recv_mark.find_child("LockedFloorPictoPlate", true, false) as MeshInstance3D if recv_mark != null else null
	var recv_picto := recv_mark.find_child("LockedFloorPicto", true, false) as Node3D if recv_mark != null else null
	var recv_lbl := recv_mark.find_child("LockedFloorNameLabel", true, false) as Label3D if recv_mark != null else null
	var wall_edge: float = ShopWorld.RECEPTION_COUNTER_WALL_EDGE_X
	var cell: float = world.grid_config.sanitized_cell_size()
	check(recv_mark != null and recv_panel != null and recv_plate != null and recv_picto != null and recv_lbl != null and is_equal_approx(recv_panel.position.x, float(ShopWorld.RECEPTION_MARKING_OFFSET_CELLS) * cell) and is_zero_approx(recv_panel.position.z) and is_equal_approx(recv_plate.position.x, recv_panel.position.x) and is_equal_approx(recv_plate.position.z, cell) and recv_plate.position.x + cell < wall_edge and recv_picto.position.x + 0.8 * cell < wall_edge and is_equal_approx(recv_lbl.position.x, recv_panel.position.x) and recv_lbl.position.x + 1.55 * cell < wall_edge and is_equal_approx(recv_lbl.position.z, -cell) and recv_panel.position.x - 3.0 * cell > -6.55, "pièce Accueil verrouillée : marquage aligné sur la grille (3 cases à gauche), plaque, pictogramme et nom hors du muret du comptoir")
	var locked_panel_aabb := locked_panel.mesh.get_aabb() if locked_panel != null and locked_panel.mesh != null else AABB()
	var locked_plate_node := locked_plate as MeshInstance3D
	var locked_halo := locked_mark.find_child("LockedFloorHalo", true, false) as MeshInstance3D if locked_mark != null else null
	var locked_halo_aabb := locked_halo.mesh.get_aabb() if locked_halo != null and locked_halo.mesh != null else AABB()
	var locked_mat_node := locked_mat as MeshInstance3D
	var locked_mat_box := locked_mat_node.mesh.get_aabb() if locked_mat_node != null and locked_mat_node.mesh != null else AABB()
	var panel_world: Vector3 = locked_root.global_position + locked_panel.position if locked_root != null and locked_panel != null else Vector3.ZERO
	var panel_node: Vector3 = world.grid_manager.cell_to_world_corner(world.grid_manager.world_to_cell(panel_world))
	var on_grid_node: bool = absf(panel_world.x - panel_node.x) < 0.01 and absf(panel_world.z - panel_node.z) < 0.01
	check(locked_panel != null and locked_plate_node != null and locked_halo != null and locked_mat_node != null and on_grid_node and is_zero_approx(locked_panel.position.x) and is_zero_approx(locked_panel.position.z) and absf(locked_panel_aabb.size.x - 6.0 * cell) < 0.01 and absf(locked_panel_aabb.size.z - 4.0 * cell) < 0.01 and absf(locked_halo_aabb.size.x - 7.0 * cell) < 0.01 and absf(locked_halo_aabb.size.z - 5.0 * cell) < 0.01 and absf(locked_mat_box.size.x - 13.0 * cell) < 0.01 and absf(locked_mat_box.size.z - 7.0 * cell) < 0.01 and is_equal_approx(locked_plate_node.position.z, cell) and locked_lbl != null and is_equal_approx(locked_lbl.position.z, -cell), "marquage verrouillé aligné sur la grille invisible : panneau 6 × 4 cases centré sur un nœud réel de GridManager, halo 7 × 5, tapis 13 × 7, plaque 2 × 2 cases, nom à z = -1 case")
	var recv_fallback_holder := Node3D.new()
	world._build_locked_floor_marking(recv_fallback_holder, g.room_def("reception"), 0.145, false)
	var recv_fallback_plate := recv_fallback_holder.find_child("LockedFloorPictoPlate", true, false) as MeshInstance3D
	check(recv_fallback_plate != null and is_zero_approx(recv_fallback_plate.position.x), "pièce Accueil verrouillée sans coque APK : marquage centré, sans décalage")
	recv_fallback_holder.free()
	check(lot_root != null and lot_root.find_child("LotStallLine*", true, false) == null and lot_root.find_child("LotCenterLine*", true, false) == null and lot_root.find_child("LotYellowBand*", true, false) == null and delivery_root != null and delivery_root.find_child("LockedFloorMarking", true, false) != null and delivery_root.find_child("LotDockStrip*", true, false) == null and delivery_root.find_child("LotDockHatch*", true, false) == null, "parcelles extérieures verrouillées : marquage bleu nuit sans ligne blanche, ligne centrale ni bande jaune")
	var slab_holder := Node3D.new()
	world._build_lot_slab(slab_holder, "parking_part_1", Color(0.25, 0.70, 0.90), true)
	world._build_lot_slab(slab_holder, "delivery_zone", Color(0.95, 0.62, 0.18), true)
	var stall_lines := 0
	var dock_hatches := 0
	for ch in slab_holder.get_children():
		if str(ch.name).begins_with("LotStallLine_"):
			stall_lines += 1
		elif str(ch.name).begins_with("LotDockHatch_"):
			dock_hatches += 1
	check(stall_lines == 4 and slab_holder.find_child("LotCenterLine*", true, false) != null and slab_holder.find_child("LotYellowBand*", true, false) != null and slab_holder.find_child("LotDockStrip*", true, false) != null and dock_hatches == 9, "parcelles débloquées : les 4 lignes blanches, la ligne centrale et la bande jaune du parking, la bande jaune et les 9 bandes noires du quai restent peintes")
	slab_holder.free()
	var glyph_holder := Node3D.new()
	var glyph_fallback := world._make_floor_picto(glyph_holder, null, Vector3.ZERO, 1.62, Vector3(-90, 180, 0), 5, "TestPicto", "TestPictoFallback", 160, 0.010, 4)
	check(glyph_fallback is Label3D and glyph_fallback.name == "TestPictoFallback" and glyph_fallback.text == "★", "repli du pictogramme au sol : étoile Label3D quand la texture APK manque")
	glyph_holder.free()
	check(world.seat_nodes.size() == 12, "12 chaises construites")
	var visible_seats := 0
	for n in world.seat_nodes:
		if n.visible:
			visible_seats += 1
	check(visible_seats == 3, "3 chaises visibles au départ")
	check(world.env.sky != null and world.sun != null, "ciel et soleil prêts")
	hud._refresh_top_bar()
	check(hud.money_label.text == g.fmt_money(g.money).trim_suffix(" €") and not hud.money_label.text.contains("€"), "HUD argent affiché sans « € » : %s (argent réel %s €)" % [hud.money_label.text, g.fmt_money(g.money)])
	check(hud.income_label.text == "+0" and hud.rep_label.text == str(int(round(g.reputation))) and hud.clients_label.text == str(g.customers.size()), "HUD barre initiale : revenu %s, réputation %s, clients %s" % [hud.income_label.text, hud.rep_label.text, hud.clients_label.text])
	check(hud.rows_box != null and not hud.menu_open, "tiroir d'améliorations fermé au départ")
	var paid := [0]
	g.repair_paid.connect(func(_b, _p, _r, _x, _cn, _dn): paid[0] += 1)
	var steps := 0
	while steps < 2500 and g.repairs_completed < 1:
		g.tick(0.1)
		world._process(0.1)
		steps += 1
	check(g.repairs_completed >= 1, "réparation terminée avec le monde attaché (%.1f s simulées)" % (steps * 0.1))
	check(paid[0] >= 1, "signal repair_paid reçu (%d)" % paid[0])
	await process_frame
	hud.open_room("main_workshop")
	check(hud.room_panel.visible and hud.current_room_id == "main_workshop", "panneau pièce ouvert sur l'atelier principal")
	var pet_grid := hud.room_body.find_child("RoomTabsGrid", true, false) as GridContainer
	var pet_tiles := 0
	if pet_grid != null:
		for ch in pet_grid.get_children():
			if str(ch.name).begins_with("RoomTab_"):
				pet_tiles += 1
	var pet_only: bool = hud.room_body.get_child_count() == 2 and hud.room_body.find_child("RoomDetailCard", true, false) != null and hud.room_body.find_child("RoomTabsGrid", true, false) != null and hud.room_body.find_child("RoomRenovationCard", true, false) == null and hud.room_body.find_child("RoomPartsPolicyCard", true, false) == null and hud.room_body.find_child("RoomStaffingCard", true, false) == null and hud.room_body.find_child("RoomReceptionNeedsCard", true, false) == null
	var pet_bar := hud.room_panel.find_child("RoomProgressBar", true, false) as ProgressBar
	check(pet_only and pet_grid != null and pet_grid.columns == 5 and pet_tiles == g.room_build_items("main_workshop").size() and pet_bar != null and pet_bar.visible and is_equal_approx(pet_bar.max_value, 19.0) and is_equal_approx(pet_bar.value, 1.0), "panneau pièce PET : seule interface de modules (carte + grille 5 colonnes de %d tuiles, 2 rangées), barre orange 1 / 19 (poste de base niveau 1, 6 modules améliorables ×3)" % g.room_build_items("main_workshop").size())
	check(hud.top_bar.visible and not hud.help_popup.visible and not hud.menu_panel.visible, "barre supérieure visible (seul HUD permanent) pendant l'inspection d'une pièce")
	check(world._focus_room_id == "main_workshop" and world._panel_inset > 0.0, "caméra cadrée sur l'atelier principal (décalée pour le panneau)")
	check(absf(world.cam_focus_target.z - 0.15) > 0.5, "cadrage décalé hors du panneau latéral")
	check(world.cam_zoom_target < 0.95, "zoom caméra ajusté (%.2f)" % world.cam_zoom_target)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	hud._unhandled_input(esc)
	await process_frame
	check(not hud.room_panel.visible and hud.top_bar.visible and world._focus_room_id == "", "Échap ferme le panneau de pièce et rétablit la vue d'ensemble")
	hud.open_room("storage")
	await process_frame
	check(hud.room_title.text == "CONSTRUIRE" and hud.room_icon != null and hud.room_icon.kind == "tab_tools" and ApkAssetLibrary.icon_texture(hud.room_icon.kind) != null, "panneau CONSTRUIRE : titre CONSTRUIRE et icône outils dans l'en-tête bleu")
	check(hud.room_count_chip != null and hud.room_count_chip.visible and hud.room_count_label.text == "0 / 1" and hud.room_title.text == "CONSTRUIRE", "panneau CONSTRUIRE : pastille 0 / 1 à la place du compteur de modules")
	var locked_name := hud.room_body.find_child("RoomLockedName", true, false) as Label
	var locked_preview := hud.room_body.find_child("RoomLockedPreview", true, false) as Control
	var locked_tex: Texture2D = locked_preview.get("texture") as Texture2D if locked_preview != null else null
	check(locked_name != null and locked_name.text == "RÉSERVE" and hud.room_body.find_child("RoomLockedBanner", true, false) != null and hud.room_body.find_child("RoomLockedDesc", true, false) != null, "panneau CONSTRUIRE : bandeau RÉSERVE et description")
	check(locked_preview != null and locked_tex != null and str(locked_tex.resource_path).ends_with("room_previews/storage.png"), "panneau CONSTRUIRE : aperçu 3D réel de la Réserve sur fond quadrillé")
	check(hud.room_body.get_child_count() >= 6, "panneau pièce verrouillée : contenu CONSTRUIRE affiché (bandeau, description, aperçu, 2 bandes, bouton)")
	check(hud.room_body.find_child("RoomDetailCard", true, false) == null and hud.room_body.find_child("RoomTabsGrid", true, false) == null and not hud.room_progress_bar.visible and hud.room_body.find_child("RoomUnlockButton", true, false) != null, "panneau pièce verrouillée : pas d'interface de modules, bouton CONSTRUIRE présent")
	var locked_benefits: Array = []
	var benefits_strip := hud.room_body.find_child("RoomLockedBenefits", true, false)
	if benefits_strip != null:
		for lbl in benefits_strip.find_children("*", "Label", true, false):
			locked_benefits.append((lbl as Label).text)
	check(locked_benefits.has("AMÉLIORER :") and locked_benefits.has("VITESSE") and locked_benefits.has("PATIENCE") and locked_benefits.has("ÉTABLIS"), "panneau CONSTRUIRE : bande AMÉLIORER avec les avantages de la Réserve (VITESSE, PATIENCE, ÉTABLIS)")
	var locked_reqs: Array = []
	var reqs_strip := hud.room_body.find_child("RoomLockedRequirements", true, false)
	if reqs_strip != null:
		for lbl in reqs_strip.find_children("*", "Label", true, false):
			locked_reqs.append((lbl as Label).text)
	check(locked_reqs.has("REQUIERT :") and locked_reqs.has("80") and locked_reqs.has("NIV. 3") and not locked_reqs.has("1 technicien"), "panneau CONSTRUIRE : bande REQUIERT avec les seuls prérequis bloquants (réputation, niveau de boutique), sans le personnel")
	g.add_full_money()
	g.add_full_reputation()
	g.upgrade_shop()
	g.upgrade_shop()
	await process_frame
	hud.open_room("storage")
	await process_frame
	var locked_unlock_btn := hud.room_body.find_child("RoomUnlockButton", true, false) as Button
	if locked_unlock_btn != null:
		locked_unlock_btn.pressed.emit()
	await process_frame
	check(not g.unlocked_rooms.has("storage") and hud._room_armed == "unlock:storage", "déblocage de pièce : premier clic sur le bouton CONSTRUIRE = armement, aucun débit")
	var locked_unlock_btn_confirm := hud.room_body.find_child("RoomUnlockButton", true, false) as Button
	if locked_unlock_btn_confirm != null:
		locked_unlock_btn_confirm.pressed.emit()
	await process_frame
	check(g.unlocked_rooms.has("storage"), "Réserve débloquée via le bouton CONSTRUIRE puis CONFIRMER")
	check(world.room_nodes.has("storage") and is_instance_valid(world.room_nodes["storage"]), "pièce Réserve reconstruite dans le monde")
	var storage_mark := world.floor_markings.get("storage") as Node3D
	var storage_floor_lbl := storage_mark.find_child("FloorNameLabel", true, false) as Label3D if storage_mark != null else null
	var storage_frame := storage_mark.find_child("FocusFrame", true, false) as Node3D if storage_mark != null else null
	var storage_picto := storage_mark.find_child("FloorPicto", true, false) if storage_mark != null else null
	var storage_mat := storage_mark.find_child("FloorMat", true, false) as MeshInstance3D if storage_mark != null else null
	check(world.floor_markings.has("storage") and not world.floor_markings.has("reception") and storage_mark != null and storage_floor_lbl != null and storage_floor_lbl.text == "RÉSERVE" and storage_mat != null and absf(storage_mat.position.y - 0.135) < 0.06 and storage_mark.find_child("FloorMatBorderH", true, false) != null and storage_picto is MeshInstance3D and storage_frame != null and storage_frame.visible, "marquage au sol PET : tapis teinté au ras du sol, bordure blanche, pictogramme et nom RÉSERVE, coins blancs visibles seulement en inspection")
	var storage_row := hud.room_body.find_child("RoomTabsGrid", true, false) as GridContainer
	var shelves_tab := hud.room_tabs.get("storage_shelves") as Button
	var shelves_badge := shelves_tab.find_child("BadgeLabel", true, false) as Label if shelves_tab != null else null
	var boxes_tab := hud.room_tabs.get("storage_boxes") as Button
	var boxes_badge := boxes_tab.find_child("BadgeLabel", true, false) as Label if boxes_tab != null else null
	var storage_buy_action := hud.room_buy_button.find_child("ActionLabel", true, false) as Label if hud.room_buy_button != null else null
	check(storage_row != null and storage_row.columns == 5 and hud.room_tabs.size() == g.room_build_items("storage").size() and hud.room_body.find_child("RoomStaffingCard", true, false) == null and hud._room_selected_item == "storage_shelves" and shelves_badge != null and shelves_badge.text == "+" and boxes_badge != null and boxes_badge.text == "+" and storage_buy_action != null and storage_buy_action.text == "CONSTRUIRE", "panneau pièce PET : Réserve ouverte → grille 5 colonnes de %d tuiles, fiche CONSTRUIRE sur le premier objet" % g.room_build_items("storage").size())
	var staff_entry := g.staffing_room_entry("storage")
	check(str(staff_entry.get("worker_type", "")) == "technician" and int(staff_entry.get("workers_required", 0)) == 1 and int(staff_entry.get("hired", 0)) == 1 and int(staff_entry.get("total_required", 0)) == 2 and str(staff_entry.get("state", "")) == "short", "staffing : données de la Réserve = 1 technicien demandé, couverture 1/2 (50 %), Partiel (affiché dans EMPLOYÉS)")
	hud._on_buy_item_pressed("storage")
	await process_frame
	check(not g.room_items.get("storage", {}).has("storage_shelves") and hud._room_armed == "buy:storage", "achat d'équipement : premier clic = armement, aucun débit")
	hud._on_buy_item_pressed("storage")
	await process_frame
	check(g.room_items.get("storage", {}).has("storage_shelves"), "équipement acheté via le panneau")
	# Intégration : caissier + 2 établis + vitesse ×4 avec le monde attaché.
	check(g.purchase_workbench(), "achat d'un 2e établi")
	check(g.hire_technician("tech_intern") and g.hire_technician("tech_intern"), "embauche de 2 techniciens")
	check(g.hire_cashier("cashier_starter"), "embauche d'un caissier")
	await process_frame
	check(world.bench_visuals.size() == 2 and world.bench_visuals.has("bench_2"), "2e établi construit dans le monde")
	var b2 = world.bench_visuals.get("bench_2")
	var main_pos: Vector2 = g.room_def("main_workshop").pos
	check(b2 != null and absf(b2.position.x - (main_pos.x + 5.5)) < 0.05 and absf(b2.position.z - (main_pos.y + 0.8)) < 0.05, "établi 2 placé dans l'Atelier principal (local 5.5, 0.8)")
	check(b2 != null and absf(b2.position.y - 0.0) < 0.01, "établi 2 posé sur le sol de l'Atelier principal (y = 0)")
	check(world.workers.size() == 3, "3 personnages employés dans le monde (2 techniciens + 1 caissier)")
	var staff_entry_done := g.staffing_room_entry("storage")
	check(int(staff_entry_done.get("hired", 0)) == 3 and int(staff_entry_done.get("total_required", 0)) == 2 and str(staff_entry_done.get("state", "")) == "complete", "staffing : après embauche, la demande de la Réserve est couverte 3/2 techniciens (100 %) et Complet")
	# Accueil : interface modules PET uniquement ; les besoins restent dans les données et l'infobulle CLIENTS.
	g.unlocked_rooms["reception"] = true
	hud.open_room("reception")
	await process_frame
	var rec_row := hud.room_body.find_child("RoomTabsGrid", true, false) as GridContainer
	check(rec_row != null and rec_row.columns == 5 and hud.room_tabs.size() == g.room_build_items("reception").size() and hud.room_body.find_child("RoomReceptionNeedsCard", true, false) == null and hud.room_tabs.has("reception_counter") and hud._room_selected_item == "reception_counter", "besoins HUD : panneau Accueil = modules PET (%d tuiles), plus de carte besoins dans la pièce" % g.room_build_items("reception").size())
	hud._refresh_top_bar()
	check(hud.clients_label.tooltip_text.contains("Besoins d'accueil") or hud.clients_label.tooltip_text.contains("Accueil : aucun client"), "besoins HUD : info besoins ajoutée à l'infobulle du compteur de clients (personnes), sans nouveau widget")
	hud._on_buy_item_pressed("reception")
	check(hud._room_armed == "buy:reception", "besoins HUD : premier clic arme l'achat d'un module d'Accueil")
	var wait_probe := {"id": "cust_need_hud", "name": "Sonde", "arrived": true, "is_in_intake": false, "intake_complete": false, "checkout_pending": false, "checkout_ready": false, "checkout_timer": 0.0, "arrival_timer": 0.0, "device_ids": [], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0, "need_id": "seat", "place": {"kind": "queue", "index": 5}}
	g.customers.append(wait_probe)
	var live_sum := g.reception_need_summary()
	var expected_seat_wait := int(live_sum.waiting_by_need.get("seat", 0))
	hud._refresh_all()
	await process_frame
	var rec_tiles_after := hud.room_body.find_child("RoomTabsGrid", true, false) as GridContainer
	check(hud._room_armed == "buy:reception" and rec_tiles_after != null and int(live_sum.waiting) >= 1 and expected_seat_wait >= 1, "besoins HUD : arrivée d'un client → besoin Confort en attente (%d) et achat armé conservé" % expected_seat_wait)
	g.customers.erase(wait_probe)
	hud._refresh_all()
	await process_frame
	hud._close_room_panel()
	await process_frame
	var storage_mark_after := world.floor_markings.get("storage") as Node3D
	var storage_frame_after := storage_mark_after.find_child("FocusFrame", true, false) as Node3D if storage_mark_after != null else null
	check(storage_frame_after != null and not storage_frame_after.visible, "marquage au sol PET : coins blancs masqués quand la pièce n'est plus inspectée")
	g.unlocked_rooms.erase("reception")
	hud._set_menu_open(false)
	var baseline_repairs := g.repairs_completed
	g.time_multiplier = 4.0
	world.game_speed = 4.0
	var steps4 := 0
	while steps4 < 1600 and g.repairs_completed == baseline_repairs:
		g.tick(0.4)
		world._process(0.1)
		steps4 += 1
	check(g.repairs_completed > baseline_repairs, "réparation terminée avec caissier + 2 établis en vitesse ×4 (%.1f s simulées)" % (steps4 * 0.4))
	g.time_multiplier = 1.0
	world.game_speed = 1.0
	await process_frame
	hud._set_menu_open(true)
	await process_frame
	check(hud.menu_open and hud.menu_panel.visible, "menu améliorations ouvert")
	check(world.input_locked, "caméra verrouillée quand le menu est ouvert")
	check(not hud.room_panel.visible and hud.top_bar.visible and not hud.help_popup.visible and world._focus_room_id == "", "menu ouvert : panneau pièce fermé, barre supérieure visible et caméra revenue à la vue d'ensemble")
	hud._on_row_pressed("visual_normal", Callable(g, "add_full_money"), false, false, "Test", "", "CONFIRMER")
	var confirm_green_ok := _pet_button_ok(hud.confirm_ok, "button_green.png", GameHUD.C_PET_GREEN)
	hud._cancel_armed()
	hud._on_row_pressed("visual_danger", Callable(g, "add_full_money"), false, true, "Test", "", "CONFIRMER")
	var confirm_red_ok := _pet_button_ok(hud.confirm_ok, "button_red.png", GameHUD.C_PET_RED)
	check(confirm_green_ok and confirm_red_ok and hud.confirm_ok.get_theme_stylebox("focus") is StyleBoxFlat, "HUD : boutons PET vert et rouge selon la confirmation, contour clavier conservé")
	hud._cancel_armed()
	var button_dark_path := "res://assets/apk_game/prison_empire/ui/sprites/button_dark_blue.png"
	var saved_button_dark: Variant = ApkAssetLibrary._sprite_cache.get(button_dark_path)
	ApkAssetLibrary._sprite_cache[button_dark_path] = null
	var fallback_hud := GameHUD.new()
	root.add_child(fallback_hud)
	fallback_hud.root = Control.new()
	fallback_hud.add_child(fallback_hud.root)
	fallback_hud._build_menu()
	var fallback_cancel: Button = null
	for candidate in fallback_hud.confirm_panel.find_children("*", "Button", true, false):
		if (candidate as Button).text == "ANNULER":
			fallback_cancel = candidate as Button
			break
	check(fallback_cancel != null and fallback_cancel.get_theme_stylebox("normal") is StyleBoxFlat, "HUD : bouton d'annulation conserve son style si la texture APK manque")
	fallback_hud.free()
	ApkAssetLibrary._sprite_cache[button_dark_path] = saved_button_dark
	for tab in ["shop", "workbenches", "employees", "training", "tools", "contracts", "system"]:
		hud._switch_tab(tab)
		await process_frame
		var expected: int = g.get_menu_rows(tab).size()
		check(expected > 0 and hud.rows_box.get_child_count() == expected, "onglet %s : %d lignes affichées" % [tab, hud.rows_box.get_child_count()])
		if tab == "employees":
			var staff_section_ok := false
			for lbl in hud.rows_box.find_children("*", "Label", true, false):
				if (lbl as Label).text == "BESOINS DES ZONES — COUVERTURE":
					staff_section_ok = true
			check(staff_section_ok, "staffing HUD : l'onglet EMPLOYÉS affiche la section BESOINS DES ZONES (couverture et bonus)")
		if tab == "shop":
			var reno_rows := {"plan": false, "paliers": false, "niveaux": false, "pieces": false, "palier_25": false}
			for lbl in hud.rows_box.find_children("*", "Label", true, false):
				var txt := (lbl as Label).text
				if txt == "PLAN DE RÉNOVATION":
					reno_rows["plan"] = true
				elif txt == "PALIERS — BONUS":
					reno_rows["paliers"] = true
				elif txt == "PAR NIVEAU DE BOUTIQUE":
					reno_rows["niveaux"] = true
				elif txt == "PAR PIÈCE":
					reno_rows["pieces"] = true
				elif txt.begins_with("25 % — Coup de neuf"):
					reno_rows["palier_25"] = true
			check(bool(reno_rows["plan"]) and bool(reno_rows["paliers"]) and bool(reno_rows["niveaux"]) and bool(reno_rows["pieces"]) and bool(reno_rows["palier_25"]), "rénovation HUD : onglet BOUTIQUE = plan global, paliers, niveaux de boutique et pièces")
			# Allègement : le détail par niveau et par pièce est replié derrière un bouton Détail.
			var shop_toggle := hud.rows_box.find_child("RenovDetailToggle", true, false) as Button
			var levels_hidden_ok := false
			var rooms_hidden_ok := false
			for lbl in hud.rows_box.find_children("*", "Label", true, false):
				var ltxt := (lbl as Label).text
				if ltxt == "PAR NIVEAU DE BOUTIQUE" and not (lbl as Label).is_visible_in_tree():
					levels_hidden_ok = true
				elif ltxt == "PAR PIÈCE" and not (lbl as Label).is_visible_in_tree():
					rooms_hidden_ok = true
			check(shop_toggle != null and shop_toggle.text == "Détail" and levels_hidden_ok and rooms_hidden_ok, "rénovation HUD : détail par niveau et par pièce replié par défaut (bouton Détail)")
			if shop_toggle != null:
				shop_toggle.pressed.emit()
				await process_frame
			var shop_toggle_back := hud.rows_box.find_child("RenovDetailToggle", true, false) as Button
			var levels_shown_ok := false
			for lbl in hud.rows_box.find_children("*", "Label", true, false):
				if (lbl as Label).text == "PAR NIVEAU DE BOUTIQUE" and (lbl as Label).is_visible_in_tree():
					levels_shown_ok = true
			check(shop_toggle_back != null and shop_toggle_back.text == "Réduire" and levels_shown_ok, "rénovation HUD : bouton Détail → sections par niveau et par pièce dépliées")
			if shop_toggle_back != null:
				shop_toggle_back.pressed.emit()
				await process_frame
			# Politique qualité déplacée dans BOUTIQUE (le panneau de pièce ne montre que les modules).
			var std_row_card := hud.rows_box.find_child("Row_parts_policy_standard", true, false)
			var econ_row_card := hud.rows_box.find_child("Row_parts_policy_economy", true, false)
			var prem_row_card := hud.rows_box.find_child("Row_parts_policy_premium", true, false)
			var std_active_ok := false
			if std_row_card != null:
				for lbl in std_row_card.find_children("*", "Label", true, false):
					if (lbl as Label).text == "Actif":
						std_active_ok = true
			check(std_row_card != null and econ_row_card != null and prem_row_card != null and std_active_ok and g.parts_policy_active_id() == "standard", "pièces HUD : politique qualité dans BOUTIQUE → 3 profils, Standard actif")
			hud._on_row_pressed("parts_policy_economy", Callable(g, "set_parts_policy").bind("economy"), false, false, "Qualité pièces : Économique", "", "CHOISIR")
			await process_frame
			check(hud.confirm_key == "parts_policy_economy" and g.parts_policy_active_id() == "standard", "pièces HUD : clic Économique → action armée, aucun changement avant confirmation")
			hud.confirm_ok.pressed.emit()
			await process_frame
			await process_frame
			var saved_policy_data: Dictionary = g._read_save_file(TycoonGame.save_path)
			var econ_note := ""
			var econ_card := hud.rows_box.find_child("Row_parts_policy_economy", true, false)
			if econ_card != null:
				for lbl in econ_card.find_children("*", "Label", true, false):
					var et := (lbl as Label).text
					if et.contains("×0,70"):
						econ_note = et
						break
			check(g.parts_policy_active_id() == "economy" and str(saved_policy_data.get("parts_policy", "")) == "economy" and econ_note.contains("×0,70") and econ_note.contains("−0,08") and econ_note.contains("3,70") and econ_note.contains("−0,06"), "pièces HUD : Économique confirmé → actif, impacts ×0,70 / −0,08 / 3,70 / −0,06 et sauvegarde immédiate")
			hud._on_row_pressed("parts_policy_premium", Callable(g, "set_parts_policy").bind("premium"), false, false, "Qualité pièces : Premium", "", "CHOISIR")
			await process_frame
			hud.confirm_ok.pressed.emit()
			await process_frame
			await process_frame
			var saved_prem_data: Dictionary = g._read_save_file(TycoonGame.save_path)
			var prem_note := ""
			var prem_card := hud.rows_box.find_child("Row_parts_policy_premium", true, false)
			if prem_card != null:
				for lbl in prem_card.find_children("*", "Label", true, false):
					var pt := (lbl as Label).text
					if pt.contains("×1,40"):
						prem_note = pt
						break
			var g_hud_load := TycoonGame.new()
			g_hud_load.setup(778)
			var hud_load_ok := g_hud_load.load_game()
			var hud_load_policy := g_hud_load.parts_policy_active_id()
			g_hud_load.free()
			check(g.parts_policy_active_id() == "premium" and str(saved_prem_data.get("parts_policy", "")) == "premium" and prem_note.contains("×1,40") and prem_note.contains("+0,12") and prem_note.contains("3,10") and prem_note.contains("+0,08") and hud_load_ok and hud_load_policy == "premium", "pièces HUD : Premium confirmé → actif, impacts ×1,40 / +0,12 / 3,10 / +0,08, sauvegarde et rechargement")
			check(hud.rows_box.find_child("Row_parts_policy_economy", true, false) != null and hud.rows_box.find_child("Row_parts_policy_standard", true, false) != null, "pièces HUD : Premium actif → Économique et Standard redeviennent sélectionnables")
			hud._on_row_pressed("parts_policy_standard", Callable(g, "set_parts_policy").bind("standard"), false, false, "Qualité pièces : Standard", "", "CHOISIR")
			await process_frame
			hud.confirm_ok.pressed.emit()
			await process_frame
			await process_frame
			check(g.parts_policy_active_id() == "standard" and str(g._read_save_file(TycoonGame.save_path).get("parts_policy", "")) == "standard", "pièces HUD : retour au profil Standard depuis BOUTIQUE et sauvegardé")
	# Passe de réparation : section dans l'onglet CONTRATS (statut, barre, 15 paliers, réclamation).
	g.repair_pass = {"season": 1, "points": 100, "claimed": [], "ends_at": Time.get_unix_time_from_system() + TycoonGame.DAY_SECONDS}
	hud._switch_tab("contracts")
	await process_frame
	var pass_section_ok := false
	for lbl in hud.rows_box.find_children("*", "Label", true, false):
		if (lbl as Label).text.begins_with("PASSE DE RÉPARATION — GRATUIT"):
			pass_section_ok = true
	var pass_status := hud.rows_box.find_child("Row_pass_status", true, false)
	var pass_bar := hud.rows_box.find_child("PassProgressBar", true, false)
	var pass_claim := hud.rows_box.find_child("Row_pass_claim_1", true, false)
	var pass_next := hud.rows_box.find_child("Row_pass_tier_2", true, false)
	var pass_last := hud.rows_box.find_child("Row_pass_tier_15", true, false)
	var pass_tier_rows := 0
	for tn in range(1, 16):
		if hud.rows_box.find_child("Row_pass_claim_%d" % tn, true, false) != null or hud.rows_box.find_child("Row_pass_tier_%d" % tn, true, false) != null:
			pass_tier_rows += 1
	var pass_bar_ok := pass_bar is ProgressBar and is_equal_approx((pass_bar as ProgressBar).value, 100.0) and is_equal_approx((pass_bar as ProgressBar).max_value, 1500.0)
	check(pass_section_ok and pass_status != null and pass_bar_ok and pass_claim != null and pass_next != null and pass_last != null and pass_tier_rows == 15, "passe HUD : onglet CONTRATS = section gratuite, statut, barre 100/1500 et les 15 paliers affichés (1 à récupérer, 2 à 15 à venir)")
	var pass_row_found := false
	for crow in g.get_menu_rows("contracts"):
		if typeof(crow) == TYPE_DICTIONARY and str((crow as Dictionary).get("key", "")) == "pass_claim_1":
			pass_row_found = typeof((crow as Dictionary).get("action")) == TYPE_CALLABLE
	check(pass_row_found, "passe HUD : la ligne de réclamation porte l'action de récupération")
	# Réclamation réelle depuis le HUD : armer, confirmer, créditer, sauvegarder, mettre à jour la ligne.
	var claim_btn := _find_first_button(pass_claim)
	var claim_btn_ok := claim_btn != null and not claim_btn.disabled
	var claim_money_before := g.money
	var claim_rep_before := g.reputation
	var claim_xp_before := g.xp
	if claim_btn_ok:
		claim_btn.pressed.emit()
	await process_frame
	check(claim_btn_ok and hud.confirm_key == "pass_claim_1" and is_equal_approx(g.money, claim_money_before), "passe HUD : premier clic sur RÉCUPÉRER arme l'action sans créditer")
	if hud.confirm_key == "pass_claim_1":
		hud.confirm_ok.pressed.emit()
		await process_frame
	var saved_pass_data: Dictionary = g._read_save_file(TycoonGame.save_path)
	var saved_pass: Dictionary = saved_pass_data.get("repair_pass", {})
	var saved_pass_claimed: Array = saved_pass.get("claimed", [])
	var saved_pass_has_1 := not saved_pass_claimed.is_empty() and int(saved_pass_claimed[0]) == 1
	var claim_row_gone := hud.rows_box.find_child("Row_pass_claim_1", true, false) == null
	var claimed_row := hud.rows_box.find_child("Row_pass_tier_1", true, false)
	check(is_equal_approx(g.money, claim_money_before + 40.0) and is_equal_approx(g.reputation, minf(TycoonGame.MAX_REPUTATION, claim_rep_before + 2.0)) and g.xp == mini(TycoonGame.XP_FOR_MAX_LEVEL, claim_xp_before + 10) and saved_pass_has_1 and claim_row_gone and claimed_row != null, "passe HUD : confirmation → +40 €, +2 rép., +10 XP, sauvegarde immédiate et ligne passée à Récupéré")
	# Allègement : les paliers à venir sont repliés par défaut derrière la frise des 15 paliers.
	var pass_future_visible := 0
	for tn in range(2, 16):
		var tier_node := hud.rows_box.find_child("Row_pass_tier_%d" % tn, true, false) as Control
		if tier_node != null and tier_node.visible:
			pass_future_visible += 1
	var pass_toggle := hud.rows_box.find_child("PassToggleBtn", true, false) as Button
	var claimed_node := claimed_row as Control
	check(claimed_node != null and claimed_node.visible and pass_future_visible == 0 and pass_toggle != null and pass_toggle.text == "Voir les 14 paliers suivants", "passe HUD : paliers à venir repliés par défaut (récupéré visible, frise des 15 + bouton Voir les 14 paliers suivants)")
	if pass_toggle != null:
		pass_toggle.pressed.emit()
		await process_frame
	var pass_expanded_visible := 0
	for tn in range(2, 16):
		var tier_node := hud.rows_box.find_child("Row_pass_tier_%d" % tn, true, false) as Control
		if tier_node != null and tier_node.visible:
			pass_expanded_visible += 1
	var pass_toggle_back := hud.rows_box.find_child("PassToggleBtn", true, false) as Button
	check(pass_expanded_visible == 14 and pass_toggle_back != null and pass_toggle_back.text == "Masquer les paliers suivants", "passe HUD : bouton Voir → les 14 paliers à venir s'affichent")
	if pass_toggle_back != null:
		pass_toggle_back.pressed.emit()
		await process_frame
	var pass_tier_2_node := hud.rows_box.find_child("Row_pass_tier_2", true, false) as Control
	var pass_tier_15_node := hud.rows_box.find_child("Row_pass_tier_15", true, false) as Control
	check(pass_tier_2_node != null and not pass_tier_2_node.visible and pass_tier_15_node != null and not pass_tier_15_node.visible, "passe HUD : bouton Masquer → paliers à venir repliés de nouveau, lignes conservées")
	# Contrôles qualité : démarrage, réclamation et abandon par clics HUD armés/confirmés dans CONTRATS.
	hud._switch_tab("contracts")
	await process_frame
	var qc_start_btn := _find_first_button(hud.rows_box.find_child("Row_quality_start_quality_welcome", true, false))
	var qc_start_click_ok := qc_start_btn != null and not qc_start_btn.disabled
	check(qc_start_click_ok and _pet_button_ok(qc_start_btn, "button_green.png", GameHUD.C_PET_GREEN) and hud.rows_box.find_child("QualitySectionBand", true, false) != null and hud.rows_box.find_child("QualityHeaderBadge", true, false) != null and hud.rows_box.find_child("QualityTrack", true, false) != null and hud.rows_box.find_child("QualityTile_quality_welcome", true, false) != null and hud.rows_box.find_child("QualityTile_quality_reliability", true, false) != null and hud.rows_box.find_child("QualityTile_quality_excellence", true, false) != null and hud.rows_box.find_child("QualityTrackCaption", true, false) != null, "contrôles qualité HUD : bandeau bleu PET à pastille, frise de 3 tuiles carrées et bouton vert DÉMARRER (texture décompilée)")
	# Allègement : les fiches verrouillées sont repliées par défaut, la frise de 3 tuiles reste visible.
	var qc_fold_toggle := hud.rows_box.find_child("QualityLockedToggle", true, false) as Button
	var qc_folded_rel := hud.rows_box.find_child("Row_quality_locked_quality_reliability", true, false) as Control
	var qc_folded_exc := hud.rows_box.find_child("Row_quality_locked_quality_excellence", true, false) as Control
	check(qc_fold_toggle != null and qc_fold_toggle.text == "Voir les 2 contrôles verrouillés" and qc_folded_rel != null and not qc_folded_rel.visible and qc_folded_exc != null and not qc_folded_exc.visible, "contrôles qualité HUD : fiches verrouillées repliées par défaut (frise 3 tuiles + bouton Voir les 2 contrôles verrouillés)")
	if qc_fold_toggle != null:
		qc_fold_toggle.pressed.emit()
		await process_frame
	var qc_shown_rel := hud.rows_box.find_child("Row_quality_locked_quality_reliability", true, false) as Control
	var qc_shown_exc := hud.rows_box.find_child("Row_quality_locked_quality_excellence", true, false) as Control
	var qc_fold_toggle_back := hud.rows_box.find_child("QualityLockedToggle", true, false) as Button
	check(qc_shown_rel != null and qc_shown_rel.visible and qc_shown_exc != null and qc_shown_exc.visible and qc_fold_toggle_back != null and qc_fold_toggle_back.text == "Masquer les contrôles verrouillés", "contrôles qualité HUD : bouton Voir → les 2 fiches verrouillées s'affichent")
	if qc_fold_toggle_back != null:
		qc_fold_toggle_back.pressed.emit()
		await process_frame
	# Relit le bouton DÉMARRER après reconstruction des lignes.
	qc_start_btn = _find_first_button(hud.rows_box.find_child("Row_quality_start_quality_welcome", true, false))
	qc_start_click_ok = qc_start_btn != null and not qc_start_btn.disabled
	if qc_start_click_ok:
		qc_start_btn.pressed.emit()
		await process_frame
	check(qc_start_click_ok and hud.confirm_key == "quality_start_quality_welcome" and g.quality_active_id() == "", "contrôles qualité HUD : premier clic sur DÉMARRER arme le contrôle sans le lancer")
	if hud.confirm_key == "quality_start_quality_welcome":
		hud.confirm_ok.pressed.emit()
		await process_frame
	var qc_saved_start: Dictionary = g._read_save_file(TycoonGame.save_path)
	var qc_saved_start_ops: Dictionary = qc_saved_start.get("ops", {})
	check(g.quality_active_id() == "quality_welcome" and str(qc_saved_start_ops.get("quality_control", {}).get("id", "")) == "quality_welcome", "contrôles qualité HUD : confirmation → contrôle Accueil actif et sauvegardé")
	var qc_section_ok := false
	for lbl in hud.rows_box.find_children("*", "Label", true, false):
		if (lbl as Label).text == "CONTRÔLES QUALITÉ — 1 ACTIF MAXIMUM":
			qc_section_ok = true
	var qc_active_row := hud.rows_box.find_child("Row_quality_active", true, false)
	var qc_bar := hud.rows_box.find_child("QualityProgressBar", true, false)
	var qc_abandon_row := hud.rows_box.find_child("Row_quality_abandon", true, false)
	var qc_locked_next := hud.rows_box.find_child("Row_quality_locked_quality_reliability", true, false)
	check(qc_section_ok and qc_active_row != null and qc_bar is ProgressBar and is_equal_approx((qc_bar as ProgressBar).value, 2.0) and is_equal_approx((qc_bar as ProgressBar).max_value, 3.0) and qc_abandon_row != null and qc_locked_next != null, "contrôles qualité HUD : onglet CONTRATS = section dédiée, contrôle actif avec barre 2/3 objectifs validés, abandon et contrôle suivant verrouillé")
	var qc_active_header := qc_active_row.find_child("QualityCardHeader", true, false) if qc_active_row != null else null
	var qc_active_objectives := qc_active_row.find_child("QualityObjectives", true, false) if qc_active_row != null else null
	var qc_locked_header := qc_locked_next.find_child("QualityCardHeader", true, false) if qc_locked_next != null else null
	var qc_locked_objectives := qc_locked_next.find_child("QualityObjectives", true, false) if qc_locked_next != null else null
	var qc_abandon_header := qc_abandon_row.find_child("QualityCardHeader", true, false) if qc_abandon_row != null else null
	var qc_abandon_pet_btn := _find_first_button(qc_abandon_row)
	check(qc_active_header != null and qc_active_objectives != null and qc_active_objectives.get_child_count() == 3 and qc_locked_header != null and qc_locked_objectives != null and qc_locked_objectives.get_child_count() == 1 and qc_abandon_header != null and qc_abandon_pet_btn != null and _pet_button_ok(qc_abandon_pet_btn, "button_red.png", GameHUD.C_PET_RED), "contrôles qualité HUD : cartes bleues PET à bandeau et 3 bandes d'objectifs, carte verrouillée sombre et bouton rouge ABANDONNER")
	hud._switch_tab("shop")
	await process_frame
	var qc_absent_outside := true
	for lbl in hud.rows_box.find_children("*", "Label", true, false):
		if (lbl as Label).text.begins_with("CONTRÔLES QUALITÉ"):
			qc_absent_outside = false
	check(qc_absent_outside, "contrôles qualité HUD : aucun widget permanent, la section n'apparaît que dans l'onglet CONTRATS")
	for i in 3:
		g._report_repair_operations(g.device_by_id("PhoneScreen"), 1.15, 1.0, "PhoneScreen")
	hud._switch_tab("contracts")
	await process_frame
	var qc_claim_btn := _find_first_button(hud.rows_box.find_child("Row_quality_claim", true, false))
	var qc_claim_click_ok := qc_claim_btn != null and not qc_claim_btn.disabled
	var qc_claim_money := g.money
	if qc_claim_click_ok:
		qc_claim_btn.pressed.emit()
		await process_frame
	check(qc_claim_click_ok and hud.confirm_key == "quality_claim" and g.quality_labels().is_empty() and is_equal_approx(g.money, qc_claim_money), "contrôles qualité HUD : premier clic sur RÉCUPÉRER arme la réclamation sans créditer")
	if hud.confirm_key == "quality_claim":
		hud.confirm_ok.pressed.emit()
		await process_frame
	var qc_saved_claim: Dictionary = g._read_save_file(TycoonGame.save_path)
	var qc_saved_claim_ops: Dictionary = qc_saved_claim.get("ops", {})
	var qc_saved_labels: Array = qc_saved_claim_ops.get("quality_labels", [])
	var qc_label_row := hud.rows_box.find_child("Row_quality_label_label_welcome", true, false)
	check(qc_claim_click_ok and is_equal_approx(g.money, qc_claim_money + 200.0) and g.quality_labels() == ["label_welcome"] and qc_saved_labels.has("label_welcome") and hud.rows_box.find_child("Row_quality_claim", true, false) == null and qc_label_row != null and qc_label_row.find_child("QualityCardHeader", true, false) != null and qc_label_row.find_child("QualityStatusPill", true, false) != null, "contrôles qualité HUD : confirmation → +200 €, label permanent affiché sur carte dorée PET et sauvegardé")
	var qc_rel_btn := _find_first_button(hud.rows_box.find_child("Row_quality_start_quality_reliability", true, false))
	var qc_rel_click_ok := qc_rel_btn != null and not qc_rel_btn.disabled
	if qc_rel_click_ok:
		qc_rel_btn.pressed.emit()
		await process_frame
		if hud.confirm_key == "quality_start_quality_reliability":
			hud.confirm_ok.pressed.emit()
			await process_frame
	var qc_rel_started := g.quality_active_id() == "quality_reliability"
	var qc_abandon_btn := _find_first_button(hud.rows_box.find_child("Row_quality_abandon", true, false))
	var qc_abandon_click_ok := qc_abandon_btn != null and not qc_abandon_btn.disabled
	if qc_abandon_click_ok:
		qc_abandon_btn.pressed.emit()
		await process_frame
		if hud.confirm_key == "quality_abandon":
			hud.confirm_ok.pressed.emit()
			await process_frame
	check(qc_rel_click_ok and qc_rel_started and qc_abandon_click_ok and g.quality_active_id() == "" and g.quality_labels() == ["label_welcome"], "contrôles qualité HUD : démarrage puis abandon armés/confirmés → contrôle actif libéré, label permanent conservé")
	# Clic sur le corps d'une ligne (hors bouton) : arme puis confirme l'action, comme le bouton.
	hud._switch_tab("tools")
	await process_frame
	var body_card: Control = null
	for ch in hud.rows_box.get_children():
		if ch is Control and str(ch.name).begins_with("Row_tool_"):
			var cand_btn := _find_first_button(ch)
			if cand_btn != null and not cand_btn.disabled:
				body_card = ch as Control
				break
	check(body_card != null, "ligne d'outil actionnable trouvée pour le clic corps de ligne")
	if body_card != null:
		var body_money := g.money
		var body_click := InputEventMouseButton.new()
		body_click.button_index = MOUSE_BUTTON_LEFT
		body_click.pressed = true
		body_card.gui_input.emit(body_click)
		await process_frame
		check(hud.confirm_key != "" and hud.confirm_panel.visible and is_equal_approx(g.money, body_money), "clic sur le corps de la ligne : action armée sans débit")
		var armed_card := hud.rows_box.get_node_or_null("Row_" + hud.confirm_key) as Control
		if armed_card != null:
			armed_card.gui_input.emit(body_click)
		else:
			hud._confirm_armed()
		await process_frame
		check(hud.confirm_key == "" and g.money < body_money, "second clic sur le corps de la ligne : achat confirmé")
	hud._switch_tab("system")
	await process_frame
	var rain_btn := _find_first_button(hud.rows_box.get_node_or_null("Row_sys_rain"))
	check(rain_btn != null, "bouton réel de la ligne Pluie trouvé")
	if rain_btn != null:
		rain_btn.pressed.emit()
		await process_frame
	check(hud.confirm_key == "sys_rain" and hud.confirm_panel.visible, "confirmation en deux temps : action armée par clic bouton")
	check((g.weather_mask & TycoonGame.WEATHER_RAIN) == 0, "aucun effet avant la confirmation")
	rain_btn = _find_first_button(hud.rows_box.get_node_or_null("Row_sys_rain"))
	check(rain_btn != null and str(rain_btn.text) == "CONFIRMER", "bouton de ligne passé à CONFIRMER")
	if rain_btn != null:
		rain_btn.pressed.emit()
		await process_frame
	world._process(0.1)
	check(hud.confirm_key == "" and not hud.confirm_panel.visible, "barre de confirmation refermée après exécution")
	check((g.weather_mask & TycoonGame.WEATHER_RAIN) != 0, "pluie activée via le bouton du menu")
	check(world.rain_particles.emitting, "particules de pluie actives")
	var rain_alpha_mid: float = world.rain_mat.albedo_color.a
	check(world._rain_amount > 0.0 and world._rain_amount < 1.0 and world.rain_particles.visible and rain_alpha_mid > 0.0 and rain_alpha_mid < ShopWorld.RAIN_BASE_ALPHA, "pluie en fondu d'apparition (%.0f %%, alpha %.2f)" % [world._rain_amount * 100.0, rain_alpha_mid])
	hud._on_row_pressed("sys_night", Callable(g, "set_time_of_day").bind("night"), false, false, "Ambiance de nuit", "Nuit", "NUIT")
	hud._on_row_pressed("sys_night", Callable(g, "set_time_of_day").bind("night"), false, false, "Ambiance de nuit", "Nuit", "NUIT")
	world._process(0.1)
	check(g.time_of_day == "night" and world._time_target_mode == "night", "ambiance nuit appliquée au monde")
	check(world._time_transitioning and world.sun.light_energy > 0.6 and world.sun.light_energy < 1.5, "transition d'ambiance en cours vers la nuit (soleil %.2f)" % world.sun.light_energy)
	hud._on_row_pressed("sys_fog", Callable(g, "toggle_weather").bind(TycoonGame.WEATHER_FOG), false, false, "Brouillard", "Météo", "ACTIVER")
	hud._on_row_pressed("sys_fog", Callable(g, "toggle_weather").bind(TycoonGame.WEATHER_FOG), false, false, "Brouillard", "Météo", "ACTIVER")
	world._process(0.1)
	check(world.env.fog_enabled, "brouillard activé (cumulé avec la pluie)")
	check(world._fog_amount > 0.0 and world._fog_amount < 1.0 and world.env.fog_density > 0.0 and world.env.fog_density < 0.022, "brouillard en fondu d'apparition (%.0f %%, densité %.4f)" % [world._fog_amount * 100.0, world.env.fog_density])
	for i in 8:
		world._process(0.1)
	check(not world._time_transitioning and world.sun.light_energy < 0.6 and is_equal_approx(world.sun.light_energy, 0.38), "nuit installée après le fondu (soleil %.2f)" % world.sun.light_energy)
	check(is_equal_approx(world._rain_amount, 1.0) and is_equal_approx(world._fog_amount, 1.0) and is_equal_approx(world.env.fog_density, 0.022) and is_equal_approx(world.rain_mat.albedo_color.a, ShopWorld.RAIN_BASE_ALPHA), "pluie et brouillard complets après le fondu (densité %.3f, alpha %.2f)" % [world.env.fog_density, world.rain_mat.albedo_color.a])
	# Disparition douce de la pluie, puis réactivation en plein fondu (reprise sans saut).
	g.toggle_weather(TycoonGame.WEATHER_RAIN)
	world._process(0.3)
	var rain_fading: float = world._rain_amount
	check(not world.rain_particles.emitting and world.rain_particles.visible and rain_fading > 0.0 and rain_fading < 1.0, "pluie en fondu de disparition (%.0f %%)" % [rain_fading * 100.0])
	g.toggle_weather(TycoonGame.WEATHER_RAIN)
	world._process(0.1)
	check(world.rain_particles.emitting and world._rain_target == 1.0 and world._rain_amount > rain_fading, "pluie réactivée en plein fondu : reprise sans saut (%.0f %%)" % [world._rain_amount * 100.0])
	for i in 3:
		world._process(0.1)
	check(is_equal_approx(world._rain_amount, 1.0) and is_equal_approx(world._fog_amount, 1.0) and world.env.fog_enabled, "pluie réinstallée, brouillard conservé")
	# Disparition douce du brouillard, sans toucher à la pluie.
	g.toggle_weather(TycoonGame.WEATHER_FOG)
	world._process(0.3)
	var fog_fading: float = world._fog_amount
	check(world.env.fog_enabled and fog_fading > 0.0 and fog_fading < 1.0 and world.env.fog_density < 0.022, "brouillard en fondu de disparition (%.0f %%, densité %.4f)" % [fog_fading * 100.0, world.env.fog_density])
	world._process(0.4)
	check(not world.env.fog_enabled and is_equal_approx(world._fog_amount, 0.0) and is_equal_approx(world._rain_amount, 1.0), "brouillard retiré sans toucher à la pluie")
	# Renversement en plein fondu d'heure : nuit → jour, puis retour vers la nuit.
	g.set_time_of_day("day")
	world._process(0.3)
	var sun_mid: float = world.sun.light_energy
	g.set_time_of_day("night")
	world._process(0.1)
	check(world._time_transitioning and world.sun.light_energy < sun_mid, "heure réorientée en plein fondu : reprise sans saut (soleil %.2f → %.2f)" % [sun_mid, world.sun.light_energy])
	world._process(0.6)
	check(not world._time_transitioning and is_equal_approx(world.sun.light_energy, 0.38) and world.sky_mat.sky_top_color.is_equal_approx(Color(0.012, 0.022, 0.075)), "nuit finale après renversement (soleil %.2f, ciel de nuit)" % world.sun.light_energy)
	# Orage seul (sans pluie cochée) : pluie implicite en fondu, éclair coupé net à l'arrêt.
	g.toggle_weather(TycoonGame.WEATHER_RAIN)
	world._process(0.7)
	g.toggle_weather(TycoonGame.WEATHER_STORM)
	world._process(0.2)
	check(world.rain_particles.emitting and world.rain_particles.visible and world._rain_target == 1.0 and world._rain_amount > 0.0 and world._rain_amount < 1.0, "orage seul : pluie implicite en fondu (%.0f %%)" % [world._rain_amount * 100.0])
	world._lightning_flash = 0.2
	world.lightning.light_energy = 1.0
	g.toggle_weather(TycoonGame.WEATHER_STORM)
	world._process(0.1)
	check(not world.rain_particles.emitting and is_zero_approx(world._lightning_flash) and is_zero_approx(world.lightning.light_energy) and world._rain_amount > 0.0 and world._rain_amount < 1.0, "orage coupé : éclair éteint net et pluie en fondu de sortie")
	world._process(0.7)
	check(not world.rain_particles.visible and is_zero_approx(world._rain_amount), "pluie implicite retirée après le fondu")
	hud._set_speed(4.0)
	check(is_equal_approx(g.time_multiplier, 4.0), "vitesse ×4 appliquée")
	hud._set_speed(1.0)
	# Popups et boutons tycoon : boost, cadeau quotidien, bonus de retour.
	await process_frame
	check(hud.boost_button != null and hud.boost_button.text == "BOOST ×2", "HUD : bouton boost prêt (BOOST ×2)")
	check(hud.daily_button != null and hud.daily_badge.visible and hud.daily_button.text == "CADEAU", "HUD : bouton cadeau avec pastille de notification")
	hud.boost_button.pressed.emit()
	await process_frame
	check(g.boost_active() and str(hud.boost_button.text).begins_with("×2  "), "HUD : boost activé et compte à rebours affiché (%s)" % hud.boost_button.text)
	hud.daily_button.pressed.emit()
	await process_frame
	check(hud.daily_popup.visible and hud.is_modal_open() and hud.blocks_world_input() and hud.daily_tiles_box.get_child_count() == TycoonGame.DAILY_REWARDS.size(), "HUD : popup cadeau du jour ouvert avec 7 tuiles")
	check(not hud.daily_claim_button.disabled and hud.daily_claim_button.text == "RÉCUPÉRER" and hud.boost_button.focus_mode == Control.FOCUS_NONE, "HUD : cadeau du jour disponible à récupérer et décor non focusable")
	var before_daily := g.money
	var day1_reward := float(g.daily_reward_for_day(1).get("money", 0.0))
	hud.daily_claim_button.pressed.emit()
	await process_frame
	check(is_equal_approx(g.money, before_daily + day1_reward) and hud.daily_claim_button.disabled and not hud.daily_badge.visible, "HUD : cadeau récupéré, bouton désactivé et pastille masquée")
	var saved_after_daily: Dictionary = g._read_save_file(TycoonGame.save_path)
	check(int(saved_after_daily.get("daily_last_day", -1)) == g.daily_last_day and int(saved_after_daily.get("daily_streak", 0)) == 1, "HUD : cadeau du jour sauvegardé immédiatement")
	check(str(hud.daily_claim_button.text) == "DÉJÀ RÉCUPÉRÉ" and hud.daily_tiles_box.get_child_count() == 7, "HUD : popup cadeau passé à l'état récupéré")
	hud._unhandled_input(esc)
	await process_frame
	check(not hud.daily_popup.visible and not hud.is_modal_open() and hud.boost_button.focus_mode == Control.FOCUS_ALL, "HUD : Échap ferme le popup cadeau et rend le focus au décor")
	# Neutralise le boost du bouton pour vérifier que le bonus de retour l'accorde bien.
	g.boost_remaining = 0.0
	g.boost_cooldown = 0.0
	hud._refresh_top_bar()
	g.last_offline_summary = {"repairs": 12, "clients": 12, "money": 515.0, "reputation": 1.16, "contracts": 1, "xp": 67, "elapsed": 1800.0, "staffed_benches": 1, "extra_money": 95.0, "extra_rep": 0.2, "extra_xp": 19, "pass_points": 225}
	hud._on_offline_report("test")
	await process_frame
	await process_frame
	check(hud.offline_popup.visible and hud.offline_body.get_child_count() >= 3 and hud.blocks_world_input() and hud.boost_button.focus_mode == Control.FOCUS_NONE, "HUD : popup bonus de retour affiché avec détails et décor non focusable")
	var offline_pass_title := false
	var offline_pass_pts := false
	for lbl in hud.offline_body.find_children("*", "Label", true, false):
		var otxt := (lbl as Label).text
		if otxt == "Passe de réparation":
			offline_pass_title = true
		elif otxt == "+225 pts":
			offline_pass_pts = true
	check(offline_pass_title and offline_pass_pts, "passe HUD : popup Bon retour = ligne Passe de réparation et +225 pts")
	check(hud.offline_claim_button.text == "RÉCUPÉRER" and not g.last_offline_summary.is_empty(), "HUD : bonus de retour prêt à récupérer")
	hud.offline_claim_button.pressed.emit()
	await process_frame
	check(not hud.offline_popup.visible and g.last_offline_summary.is_empty() and g.boost_active() and hud.boost_button.focus_mode == Control.FOCUS_ALL, "HUD : bonus de retour récupéré, popup fermé, boost actif et focus rendu")
	g.boost_remaining = 0.0
	g.boost_cooldown = 0.0
	g.last_offline_summary = {"repairs": 1, "clients": 1, "money": 35.0, "reputation": 0.08, "contracts": 0, "xp": 4, "elapsed": 60.0, "staffed_benches": 1, "extra_money": 0.0, "extra_rep": 0.0, "extra_xp": 0}
	hud._open_offline_popup()
	await process_frame
	hud._unhandled_input(esc)
	await process_frame
	check(not hud.offline_popup.visible and g.boost_active() and g.last_offline_summary.is_empty() and hud.boost_button.focus_mode == Control.FOCUS_ALL, "HUD : Échap sur le bonus de retour récupère le boost et ferme le popup")
	hud._on_toast("Test de notification", "info")
	await process_frame
	var found_toast := false
	for t in hud.toast_box.get_children():
		for c in t.get_children():
			if c is Label and str(c.text) == "Test de notification":
				found_toast = true
	check(found_toast, "toast affiché (cap %d)" % hud.toast_box.get_child_count())
	# Chargement d'une sauvegarde nuit + brouillard : état appliqué immédiatement, sans fondu.
	g.time_of_day = "night"
	g.weather_mask = TycoonGame.WEATHER_FOG
	var load_save_ok: bool = g.save_game()
	g.time_of_day = "day"
	g.weather_mask = 0
	g.boot()
	await process_frame
	check(load_save_ok and g.time_of_day == "night" and g.weather_mask == TycoonGame.WEATHER_FOG, "sauvegarde nuit + brouillard rechargée")
	check(world._time_target_mode == "night" and not world._time_transitioning and is_equal_approx(world.sun.light_energy, 0.38) and world.env.fog_enabled and is_equal_approx(world._fog_amount, 1.0) and not world.rain_particles.emitting, "chargement : nuit et brouillard appliqués immédiatement, sans fondu")
	hud._switch_tab("system")
	await process_frame
	var ng_btn := _find_first_button(hud.rows_box.get_node_or_null("Row_system_new_game"))
	check(ng_btn != null, "bouton réel Nouvelle partie trouvé")
	if ng_btn != null:
		ng_btn.pressed.emit()
	else:
		hud._on_row_pressed("system_new_game", Callable(g, "new_game"), true, true, "Nouvelle partie", "", "RECOMMENCER")
	await process_frame
	check(hud.confirm_key == "system_new_game" and hud.confirm_panel.visible, "nouvelle partie : première pression = armement")
	check(g.unlocked_rooms.has("storage"), "aucune remise à zéro avant confirmation")
	ng_btn = _find_first_button(hud.rows_box.get_node_or_null("Row_system_new_game"))
	if ng_btn != null:
		ng_btn.pressed.emit()
	else:
		hud._on_row_pressed("system_new_game", Callable(g, "new_game"), true, true, "Nouvelle partie", "", "RECOMMENCER")
	await process_frame
	check(is_equal_approx(g.money, 750.0) and g.unlocked_rooms.size() == 1 and g.employees.is_empty(), "nouvelle partie : état réinitialisé après confirmation")
	check(not hud.confirm_panel.visible, "barre de confirmation masquée après nouvelle partie")
	check(not hud.menu_open and not hud.menu_panel.visible, "menu fermé après nouvelle partie")
	check(not hud.room_panel.visible, "panneau pièce fermé après nouvelle partie")
	check(world.bench_visuals.size() == 1 and world.workers.has("free_agent"), "monde réinitialisé (établi + gérant)")
	check(world.bench_visuals.has("bench_1") and world.room_nodes.has("storage"), "pièces reconstruites après nouvelle partie")
	check(world.env.fog_enabled == false and not world.rain_particles.emitting and not world.rain_particles.visible and is_zero_approx(world._rain_amount) and is_zero_approx(world._fog_amount) and not world._time_transitioning, "météo réinitialisée après nouvelle partie")
	check(not g.boost_active() and g.daily_last_day == -1 and hud.daily_badge.visible and not hud.daily_popup.visible and not hud.offline_popup.visible, "nouvelle partie : boost, cadeau et popups réinitialisés")
	# ── Barre PET : seul HUD permanent, aucun widget mission ni dock ──
	await process_frame
	await process_frame
	check(hud.get("objective_card") == null and hud.get("express_card") == null and hud.get("workshop_card") == null and hud.get("left_col") == null and hud.get("stats_card") == null and hud.get("bottom_dock") == null and hud.get("help_btn") == null and hud.get("xp_bar") == null, "HUD PET : plus de cartes missions, de statistiques, de colonne gauche, de dock ni d'en-tête XP (seule la barre supérieure reste)")
	check(ApkAssetLibrary.sprite_texture("prison_hand") != null and ApkAssetLibrary.sprite_texture("prison_money") != null and ApkAssetLibrary.sprite_texture("prison_people") != null and ApkAssetLibrary.sprite_texture("prison_guard") != null and ApkAssetLibrary.sprite_texture("prison_janitor") != null and ApkAssetLibrary.sprite_texture("prison_button_green") != null and ApkAssetLibrary.sprite_texture("prison_button_red") != null and ApkAssetLibrary.sprite_texture("prison_button_gold") != null and ApkAssetLibrary.sprite_texture("prison_button_grey") != null, "HUD PET : sprites réels de l'APK décompilé chargés (main, billet, portraits, boutons)")
	var pet_export_cfg := FileAccess.get_file_as_string("res://export_presets.cfg")
	var export_sprites_ok := pet_export_cfg != ""
	for sp in ["icon_hand", "icon_money", "icon_people", "icon_guard", "icon_janitor", "button_green", "button_red", "button_gold", "button_grey", "icon_balance", "icon_energy", "icon_gems", "icon_sleep", "icon_information", "icon_plus__s1206"]:
		if not pet_export_cfg.contains("res://assets/apk_game/prison_empire/ui/sprites/" + sp + ".png"):
			export_sprites_ok = false
	check(export_sprites_ok, "export Windows : les 15 sprites PET décompilés du HUD sont inclus dans export_presets.cfg")
	check(hud.daily_badge.visible and hud.get("info_badge") == null and hud.info_button.get_child_count() == 1, "HUD PET : pastille cadeau sur CADEAU uniquement (aucun badge étranger sur le « i »)")
	# L'aide masque la main du tutoriel ; on la rétablit ensuite pour contrôler son placement.
	hud._toggle_help_popup()
	await process_frame
	var bar_help_hides_tutorial: bool = hud.help_popup.visible and not hud.tutorial_layer.visible and not hud.tutorial_hand.visible
	hud._toggle_help_popup()
	hud._start_boutique_tutorial()
	await process_frame
	check(bar_help_hides_tutorial and not hud.help_popup.visible, "HUD : ouvrir l'aide par « i » masque la main du tutoriel")
	# Main pointeuse du tutoriel sur le panneau argent de la barre.
	var tutorial_on: bool = hud.tutorial_layer != null and hud.tutorial_layer.visible and hud.tutorial_hand != null and hud.tutorial_hand.visible and hud.tutorial_hint != null and hud.tutorial_hint.visible
	check(tutorial_on and hud.tutorial_target == hud.money_panel and hud.tutorial_hand.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.tutorial_layer.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.tutorial_label.text.contains("argent"), "tutoriel PET : main pointeuse et bulle affichées sur le panneau argent sans bloquer les clics")
	var hand_tex := hud.tutorial_hand.pet_texture()
	check(hand_tex != null and str(hand_tex.resource_path).ends_with("icon_hand.png"), "tutoriel PET : main pointeuse = sprite réel icon_hand.png (APK décompilé)")
	await process_frame
	var bar_money_rect := hud.money_panel.get_global_rect()
	var hand_rect := hud.tutorial_hand.get_global_rect()
	var hint_rect := hud.tutorial_hint.get_global_rect()
	check(hand_rect.intersects(bar_money_rect) and hand_rect.end.y <= hud.root.get_global_rect().end.y + 0.5 and not hand_rect.intersects(hint_rect), "tutoriel PET : main bleue sous le panneau argent, dans l'écran et sans recouvrir la bulle")
	hud._on_money_panel_pressed()
	await process_frame
	check(hud.menu_open and not hud.tutorial_layer.visible and not hud.tutorial_hand.visible, "tutoriel PET : la main disparaît dès l'ouverture de la boutique")
	hud._set_menu_open(false)
	await process_frame
	# Panneau de pièce bleu à onglets et fiche avec bouton vert chiffré.
	g.money = 5000.0
	g.reputation = 100.0
	hud._refresh_all()
	hud.open_room("main_workshop")
	await process_frame
	await process_frame
	var room_defs: Array = g.room_build_items("main_workshop")
	check(hud.room_tabs.size() == room_defs.size() and hud.room_tabs.has("chair") and hud.room_tabs.has("plant") and hud.room_detail_card != null and hud._room_selected_item == "chair", "panneau PET : grille d'onglets complète (%d onglets) et fiche sur la prochaine installation" % hud.room_tabs.size())
	var workbench_tab := hud.room_tabs.get("workbench") as Button
	var chair_tab := hud.room_tabs.get("chair") as Button
	var wb_badge := workbench_tab.find_child("BadgeLabel", true, false) as Label if workbench_tab != null else null
	var ch_badge := chair_tab.find_child("BadgeLabel", true, false) as Label if chair_tab != null else null
	check(wb_badge != null and wb_badge.text == "✓" and ch_badge != null and ch_badge.text == "+", "panneau PET : badges ✓ vert (installé) et + orange (à installer)")
	var buy_btn := hud.room_buy_button
	var buy_action := buy_btn.find_child("ActionLabel", true, false) as Label if buy_btn != null else null
	var buy_price := buy_btn.find_child("PriceLabel", true, false) as Label if buy_btn != null else null
	check(buy_btn != null and not buy_btn.disabled and buy_action != null and buy_action.text == "CONSTRUIRE" and buy_price != null and buy_price.text == "250 €" and _pet_button_ok(buy_btn, "button_green.png", GameHUD.C_PET_GREEN), "panneau PET : fiche avec gros bouton vert chiffré CONSTRUIRE 250 € (texture décompilée)")
	var plant_tab := hud.room_tabs.get("plant") as Button
	var had_plant_tab := plant_tab != null
	if had_plant_tab:
		plant_tab.pressed.emit()
	await process_frame
	var locked_action := hud.room_buy_button.find_child("ActionLabel", true, false) as Label if hud.room_buy_button != null else null
	var locked_price := hud.room_buy_button.find_child("PriceLabel", true, false) as Label if hud.room_buy_button != null else null
	check(had_plant_tab and hud.room_buy_button != null and not hud.room_buy_button.disabled and locked_action != null and locked_action.text == "CONSTRUIRE" and locked_price != null and locked_price.text == "300 €" and hud._room_selected_item == "plant", "panneau PET : clic sur un objet verrouillé → fiche CONSTRUIRE chiffrée active, sans ordre imposé")
	var money_before_plant := g.money
	hud.room_buy_button.pressed.emit()
	await process_frame
	var plant_arm_action := hud.room_buy_button.find_child("ActionLabel", true, false) as Label if hud.room_buy_button != null else null
	check(hud._room_armed == "buy:main_workshop" and not g.room_items.get("main_workshop", {}).has("plant") and is_equal_approx(g.money, money_before_plant) and plant_arm_action != null and plant_arm_action.text == "CONFIRMER" and _pet_button_ok(hud.room_buy_button, "button_gold.png", GameHUD.C_PET_ORANGE), "panneau PET : bouton de la fiche d'un objet verrouillé → premier clic = CONFIRMER or, aucun débit")
	hud.room_buy_button.pressed.emit()
	await process_frame
	await process_frame
	check(g.room_items.get("main_workshop", {}).has("plant") and not g.room_items.get("main_workshop", {}).has("chair") and g.room_items["main_workshop"].size() == 2 and hud._room_armed == "" and hud._room_selected_item == "chair" and is_equal_approx(g.money, money_before_plant - 300.0) and hud.room_count_label.text == "2 / 7", "panneau PET : second clic sur CONFIRMER → la plante hors ordre est achetée seule (300 €), fiche, tuile et compteur 2 / 7 mis à jour")
	var chair_tab_again := hud.room_tabs.get("chair") as Button
	if chair_tab_again != null:
		chair_tab_again.pressed.emit()
	await process_frame
	hud._on_buy_item_pressed("main_workshop")
	await process_frame
	var armed_action := hud.room_buy_button.find_child("ActionLabel", true, false) as Label if hud.room_buy_button != null else null
	check(hud._room_armed == "buy:main_workshop" and not g.room_items.get("main_workshop", {}).has("chair") and armed_action != null and armed_action.text == "CONFIRMER" and _pet_button_ok(hud.room_buy_button, "button_gold.png", GameHUD.C_PET_ORANGE), "panneau PET : premier clic = bouton or CONFIRMER, aucun débit")
	hud._on_buy_item_pressed("main_workshop")
	await process_frame
	check(g.room_items.get("main_workshop", {}).has("chair") and hud._room_armed == "" and hud._room_selected_item == str(g.next_room_item("main_workshop").get("id", "")), "panneau PET : achat confirmé, fiche sur l'équipement suivant")
	var room_bar_after := hud.room_panel.find_child("RoomProgressBar", true, false) as ProgressBar
	check(room_bar_after != null and is_equal_approx(room_bar_after.max_value, 19.0) and is_equal_approx(room_bar_after.value, 3.0) and hud.room_count_label.text == "3 / 7", "panneau pièce PET : après installation, barre orange 3 / 19 (avancement complet) et compteur à 3 / 7 modules")
	# Module installé améliorable : bouton vert AMÉLIORER, bande d'effets Niv 1 → Niv 2, deux confirmations.
	var chair_tab_up := hud.room_tabs.get("chair") as Button
	var chair_badge_up := chair_tab_up.find_child("BadgeLabel", true, false) as Label if chair_tab_up != null else null
	check(chair_badge_up != null and chair_badge_up.text == "+1", "panneau pièce PET : module installé améliorable → badge vert +1")
	if chair_tab_up != null:
		chair_tab_up.pressed.emit()
		await process_frame
	var up_btn := hud.room_buy_button
	var up_action := up_btn.find_child("ActionLabel", true, false) as Label if up_btn != null else null
	var up_price := up_btn.find_child("PriceLabel", true, false) as Label if up_btn != null else null
	var up_effect := hud.room_detail_card.find_child("RoomModuleEffect", true, false) as Label if hud.room_detail_card != null else null
	var up_next := hud.room_detail_card.find_child("RoomModuleNext", true, false) as Label if hud.room_detail_card != null else null
	check(up_btn != null and not up_btn.disabled and up_action != null and up_action.text == "AMÉLIORER" and up_price != null and up_price.text == "150 €" and _pet_button_ok(up_btn, "button_green.png", GameHUD.C_PET_GREEN) and up_effect != null and up_effect.text == "+2 %" and up_next != null and up_next.text == "+3 %" and up_effect.tooltip_text.contains("2 % vitesse de réparation") and up_effect.tooltip_text.contains("3 % vitesse de réparation"), "panneau pièce PET : module installé → bouton vert AMÉLIORER 150 € et bande d'effets à icônes (+2 % → +3 % vitesse, infobulle complète)")
	var money_before_up := g.money
	var speed_total_lv1 := g.total_speed_bonus()
	up_btn.pressed.emit()
	await process_frame
	var arm_up_action := hud.room_buy_button.find_child("ActionLabel", true, false) as Label if hud.room_buy_button != null else null
	check(hud._room_armed == "upgrade:main_workshop:chair" and g.room_item_level("main_workshop", "chair") == 1 and is_equal_approx(g.money, money_before_up) and arm_up_action != null and arm_up_action.text == "CONFIRMER" and _pet_button_ok(hud.room_buy_button, "button_gold.png", GameHUD.C_PET_ORANGE), "panneau pièce PET : amélioration → premier clic = bouton or CONFIRMER, aucun débit")
	hud._on_upgrade_item_pressed("main_workshop", "chair")
	await process_frame
	await process_frame
	var up2_btn := hud.room_buy_button
	var up2_price := up2_btn.find_child("PriceLabel", true, false) as Label if up2_btn != null else null
	check(g.room_item_level("main_workshop", "chair") == 2 and is_equal_approx(g.money, money_before_up - 150.0) and up2_price != null and up2_price.text == "300 €" and absf((g.total_speed_bonus() - speed_total_lv1) - 0.01) < 0.001, "panneau pièce PET : amélioration confirmée → niveau 2, 150 € débités, prochaine amélioration 300 € et vitesse réelle +3 %")
	up2_btn.pressed.emit()
	await process_frame
	var up3_btn := hud.room_buy_button
	up3_btn.pressed.emit()
	await process_frame
	await process_frame
	var max_action := hud.room_buy_button.find_child("ActionLabel", true, false) as Label if hud.room_buy_button != null else null
	var chair_tab_max := hud.room_tabs.get("chair") as Button
	var max_badge := chair_tab_max.find_child("BadgeLabel", true, false) as Label if chair_tab_max != null else null
	var chair_mult_ok := absf(g.room_item_bonus_multiplier(g.room_item_level("main_workshop", "chair")) - 2.0) < 0.01
	var chair_speed_ok := absf((g.total_speed_bonus() - speed_total_lv1) - 0.02) < 0.001
	var room_bar_lv3 := hud.room_panel.find_child("RoomProgressBar", true, false) as ProgressBar
	check(g.room_item_level("main_workshop", "chair") == 3 and hud.room_buy_button != null and hud.room_buy_button.disabled and max_action != null and max_action.text == "NIVEAU MAX" and max_badge != null and max_badge.text == "MAX" and chair_mult_ok and chair_speed_ok and room_bar_lv3 != null and is_equal_approx(room_bar_lv3.max_value, 19.0) and is_equal_approx(room_bar_lv3.value, 5.0), "panneau pièce PET : niveau 3 max → bouton NIVEAU MAX désactivé, badge MAX, bonus ×2, vitesse réelle +4 % et barre orange 5 / 19")
	# Barre orange pleine : tous les modules de l'Atelier niveau 3 → pièce pleinement améliorée.
	var prev_ws_items: Dictionary = g.room_items["main_workshop"].duplicate()
	var prev_ws_levels: Dictionary = g.room_item_levels.get("main_workshop", {}).duplicate()
	var full_ws_owned: Dictionary = {}
	var full_ws_lv3: Dictionary = {}
	for raw_item in room_defs:
		var full_id := str((raw_item as Dictionary).get("id", ""))
		full_ws_owned[full_id] = true
		full_ws_lv3[full_id] = 3
	g.room_items["main_workshop"] = full_ws_owned
	g.room_item_levels["main_workshop"] = full_ws_lv3
	hud._refresh_room_panel()
	await process_frame
	var full_hud_bar := hud.room_panel.find_child("RoomProgressBar", true, false) as ProgressBar
	var full_hud_ok := full_hud_bar != null and is_equal_approx(full_hud_bar.max_value, 19.0) and is_equal_approx(full_hud_bar.value, full_hud_bar.max_value) and full_hud_bar.tooltip_text == "Pièce pleinement améliorée" and g.is_room_fully_upgraded("main_workshop") and g.room_item_level("main_workshop", "workbench") == 1
	g.room_items["main_workshop"] = prev_ws_items
	g.room_item_levels["main_workshop"] = prev_ws_levels
	hud._refresh_room_panel()
	await process_frame
	check(full_hud_ok, "panneau pièce PET : barre orange pleine 19 / 19 quand la pièce est pleinement améliorée (infobulle dédiée, poste de base niveau 1)")
	g.save_game()
	var saved_up_data: Dictionary = g._read_save_file(TycoonGame.save_path)
	var saved_lvls = saved_up_data.get("room_item_levels", {})
	var saved_chair_lvl := int(saved_lvls.get("main_workshop", {}).get("chair", 0)) if typeof(saved_lvls) == TYPE_DICTIONARY and typeof(saved_lvls.get("main_workshop", {})) == TYPE_DICTIONARY else 0
	var g_lvl_load := TycoonGame.new()
	g_lvl_load.setup(779)
	var lvl_load_ok := g_lvl_load.load_game()
	var lvl_loaded := g_lvl_load.room_item_level("main_workshop", "chair")
	g_lvl_load.free()
	check(saved_chair_lvl == 3 and lvl_load_ok and lvl_loaded == 3, "panneau pièce PET : niveau 3 du module sauvegardé et rechargé")
	var g_rep := TycoonGame.new()
	g_rep.setup(781)
	g_rep.money = 1000.0
	g_rep.reputation = 10.0
	g_rep.unlocked_rooms["main_workshop"] = true
	g_rep.room_items["main_workshop"] = {"plant": true}
	var rep_l1_text := g_rep.room_item_effect_text("main_workshop", "plant", 1)
	var rep_up_ok := g_rep.upgrade_room_item("main_workshop", "plant")
	var rep_l2_text := g_rep.room_item_effect_text("main_workshop", "plant", 2)
	check(rep_up_ok and g_rep.room_item_level("main_workshop", "plant") == 2 and absf(g_rep.reputation - 15.0) < 0.001 and absf(g_rep.money - 820.0) < 0.01 and rep_l1_text == "+10 réputation" and rep_l2_text == "+15 réputation", "panneau pièce PET : amélioration d'un module à réputation → +5 rép. réelle (10 → 15), 180 € débités, bande d'effets cohérente")
	g_rep.free()
	var g_any := TycoonGame.new()
	g_any.setup(783)
	g_any.money = 5000.0
	g_any.unlocked_rooms["main_workshop"] = true
	var any_ok := g_any.purchase_room_item("main_workshop", "plant")
	check(any_ok and g_any.is_room_item_purchased("main_workshop", "plant") and not g_any.is_room_item_purchased("main_workshop", "chair") and not g_any.can_purchase_room_item("main_workshop", "plant"), "panneau PET : achat direct d'un objet verrouillé hors ordre (tuile sélectionnée), sans imposer les précédents")
	g_any.free()
	var g_full := TycoonGame.new()
	g_full.setup(782)
	g_full.unlocked_rooms["main_workshop"] = true
	var full_ids: Array = []
	var full_lv2: Dictionary = {}
	var full_owned: Dictionary = {}
	for raw_item in g_full.room_build_items("main_workshop"):
		var fid := str((raw_item as Dictionary).get("id", ""))
		full_ids.append(fid)
		full_owned[fid] = true
		full_lv2[fid] = 2
	g_full.room_items["main_workshop"] = full_owned
	g_full.room_item_levels["main_workshop"] = full_lv2.duplicate()
	var full_max := g_full.get_room_upgrade_max_progress("main_workshop")
	var almost_ok := full_max == 19 and g_full.get_room_upgrade_progress("main_workshop") == 13 and not g_full.is_room_fully_upgraded("main_workshop")
	var bench_capped_ok := g_full.room_item_level("main_workshop", "workbench") == 1 and is_zero_approx(g_full.room_item_upgrade_cost("main_workshop", "workbench"))
	var full_lv3: Dictionary = {}
	for fid in full_ids:
		full_lv3[fid] = 3
	g_full.room_item_levels["main_workshop"] = full_lv3
	check(almost_ok and bench_capped_ok and g_full.get_room_upgrade_progress("main_workshop") == 19 and g_full.get_room_upgrade_max_progress("main_workshop") == 19 and g_full.is_room_fully_upgraded("main_workshop"), "panneau pièce PET : barre orange pleine à 19 / 19 (tous modules niveau 3, poste de base plafonné niveau 1) = pièce pleinement améliorée, jamais pleine avant")
	g_full.free()
	var chair_def := {}
	for room_item in room_defs:
		if typeof(room_item) == TYPE_DICTIONARY and str((room_item as Dictionary).get("id", "")) == "chair":
			chair_def = room_item
	var chair_local: Vector2 = chair_def.get("local", Vector2.ZERO)
	var chair_at_slot := false
	if world.main_props_root != null:
		for prop in world.main_props_root.get_children():
			if prop is Node3D and (prop as Node3D).position.distance_to(Vector3(chair_local.x, 0.02, chair_local.y)) < 0.05:
				chair_at_slot = true
				break
	check(chair_at_slot and g.placed_objects.is_empty(), "panneau PET : équipement installé à son emplacement prédéfini (%.2f, %.2f), sans objet de grille" % [chair_local.x, chair_local.y])
	hud._close_room_panel()
	await process_frame
	# Panneau verrouillé « CONSTRUIRE » : bouton vert chiffré, puis actif quand les conditions sont remplies.
	hud.open_room("storage")
	await process_frame
	await process_frame
	var unlock_btn := hud.room_body.find_child("RoomUnlockButton", true, false) as Button
	var unlock_action := unlock_btn.find_child("ActionLabel", true, false) as Label if unlock_btn != null else null
	var unlock_price := unlock_btn.find_child("PriceLabel", true, false) as Label if unlock_btn != null else null
	check(unlock_btn != null and unlock_btn.disabled and unlock_action != null and unlock_action.text == "CONSTRUIRE" and unlock_price != null and unlock_price.text.contains("1 200") and unlock_btn.size_flags_horizontal == Control.SIZE_SHRINK_CENTER, "panneau CONSTRUIRE : pièce verrouillée → gros bouton centré CONSTRUIRE chiffré (désactivé sans conditions)")
	g.reputation = 500.0
	g.money = 10000.0
	g.upgrade_shop()
	g.upgrade_shop()
	hud._refresh_all()
	await process_frame
	await process_frame
	var ready_btn := hud.room_body.find_child("RoomUnlockButton", true, false) as Button
	check(ready_btn != null and not ready_btn.disabled and _pet_button_ok(ready_btn, "button_green.png", GameHUD.C_PET_GREEN), "panneau CONSTRUIRE : conditions remplies → bouton vert chiffré CONSTRUIRE actif (texture décompilée)")
	hud._close_room_panel()
	await process_frame
	# Cartes employés à alerte rouge.
	check(g.hire_technician("tech_intern"), "cartes employés PET : technicien embauché pour le test")
	hud._set_menu_open(true)
	hud._switch_tab("employees")
	await process_frame
	await process_frame
	var tech_id := str(g.tech_employees()[0].id)
	var fire_card := hud.rows_box.get_node_or_null("Row_tech_fire_" + tech_id) as PanelContainer
	var fire_btn := fire_card.find_child("EmployeeButton", true, false) as Button if fire_card != null else null
	var fire_act := fire_btn.find_child("ActionLabel", true, false) as Label if fire_btn != null else null
	var fire_total := fire_card.find_child("TotalLabel", true, false) as Label if fire_card != null else null
	check(fire_card != null and fire_btn != null and fire_act != null and fire_act.text == "LICENCIER" and _pet_button_ok(fire_btn, "button_red.png", GameHUD.C_PET_RED), "cartes employés PET : bouton LICENCIER rouge (texture décompilée) et nom de la ligne conservé")
	var fire_portrait := fire_card.find_child("Portrait", true, false) as TextureRect if fire_card != null else null
	check(fire_portrait != null and fire_portrait.texture != null and str(fire_portrait.texture.resource_path).ends_with("icon_guard.png"), "cartes employés PET : portrait 3D réel du technicien (icon_guard.png)")
	check(fire_btn != null and fire_btn.focus_mode == Control.FOCUS_ALL, "cartes employés PET : bouton d'action focusable au clavier")
	var fire_focus := fire_btn.get_theme_stylebox("focus") as StyleBoxFlat if fire_btn != null else null
	check(fire_focus != null and fire_focus.bg_color.a < 0.01 and fire_focus.border_width_left >= 2, "cartes employés PET : contour de focus clavier visible par-dessus le bouton texture")
	var tech_hire_card := hud.rows_box.get_node_or_null("Row_tech_hire") as PanelContainer
	var tech_hire_tri := tech_hire_card.find_child("AlertTriangle", true, false) as Control if tech_hire_card != null else null
	check(tech_hire_tri != null and tech_hire_tri.visible, "cartes employés PET : carte bloquée avec triangle d'alerte rouge")
	check(fire_total != null and fire_total.text.begins_with("TOTAL : -") and fire_total.get_theme_color("font_color").is_equal_approx(GameHUD.C_PET_RED_VIF), "cartes employés PET : total des salaires négatif en rouge")
	var cash_card := hud.rows_box.get_node_or_null("Row_cashier_hire") as PanelContainer
	var cash_sb := cash_card.get_theme_stylebox("panel") as StyleBoxFlat if cash_card != null else null
	var cash_tri := cash_card.find_child("AlertTriangle", true, false) as Control if cash_card != null else null
	var cash_eff := cash_card.find_child("EffectifLabel", true, false) as Label if cash_card != null else null
	var cash_wage := cash_card.find_child("WageLabel", true, false) as Label if cash_card != null else null
	var cash_btn := cash_card.find_child("EmployeeButton", true, false) as Button if cash_card != null else null
	var cash_act := cash_btn.find_child("ActionLabel", true, false) as Label if cash_btn != null else null
	var cash_price := cash_btn.find_child("PriceLabel", true, false) as Label if cash_btn != null else null
	var cash_btn_sb := cash_btn.get_theme_stylebox("normal") as StyleBoxFlat if cash_btn != null else null
	var cash_portrait := cash_card.find_child("Portrait", true, false) as TextureRect if cash_card != null else null
	check(cash_card != null and cash_sb != null and cash_sb.bg_color.is_equal_approx(GameHUD.C_PET_NAVY) and cash_tri != null and cash_tri.visible and cash_eff != null and cash_eff.text == "0/1" and cash_eff.get_theme_color("font_color").is_equal_approx(GameHUD.C_PET_RED_VIF) and cash_portrait != null and cash_portrait.texture != null and str(cash_portrait.texture.resource_path).ends_with("icon_janitor.png"), "cartes employés PET : fond bleu nuit, portrait réel caissier, effectif 0/1 en rouge et triangle d'alerte")
	check(cash_wage != null and cash_wage.text.begins_with("-") and cash_wage.text.ends_with("/min") and cash_btn != null and not cash_btn.disabled and cash_act != null and cash_act.text == "EMBAUCHER" and cash_price != null and cash_price.text != "" and _pet_button_ok(cash_btn, "button_green.png", GameHUD.C_PET_GREEN), "cartes employés PET : salaire négatif rouge et bouton vert chiffré EMBAUCHER (texture décompilée)")
	if cash_btn != null:
		cash_btn.pressed.emit()
		await process_frame
	check(hud.confirm_key == "cashier_hire" and hud.confirm_panel.visible and g.hired_cashier_count() == 0, "cartes employés PET : clic sur le bouton vert = action armée, aucune embauche avant confirmation")
	hud._cancel_armed()
	await process_frame
	hud._set_menu_open(false)
	await process_frame
	hud.queue_free()
	world.queue_free()
	g.queue_free()
	await process_frame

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

func _test_upgrade_visuals() -> void:
	## Verrouille le lien niveau → visuel : extras de caisse (niveaux 0/1/2), étoiles de l'enseigne
	## (une par niveau, ailes et couronne), badge « NIV. n » et équipement des modules (niveaux 2/3),
	## équipements d'établi visibles selon le palier, puis reconstruction après game_reset.
	print("[4b] Visuels liés au niveau (caisse, enseigne, modules, établis, reset)")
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
	g.add_full_money()
	g.add_full_reputation()
	# Caisse du comptoir principal : niveau 0 = aucun extra ; niveau 2 = galon, liseré, extrémités et
	# second écran ; niveau 3 = arche dorée (2 poteaux + 2 lampes, panneau EXPRESS, étoile).
	check(world.get_node_or_null("CashDeskExtras") == null and g.cash_desk_level == 0, "caisse niveau 1 (Basique) : aucun extra construit")
	var cash1_up := g.upgrade_cash_desk()
	await process_frame
	var cash1 := world.get_node_or_null("CashDeskExtras") as Node3D
	var cash1_id := cash1.get_instance_id() if cash1 != null else 0
	var cash_lvl2_ok: bool = cash1_up and cash1 != null \
		and cash1.get_node_or_null("CashDeskGoldEdge") != null \
		and cash1.get_node_or_null("CashDeskLed") != null \
		and _child_count_at(cash1, Vector3(1.672, 0.51, -2.35), true) == 2 \
		and _child_count_at(cash1, Vector3(1.37, 1.40, -2.32)) == 1 \
		and cash1.get_node_or_null("CashDeskArchBeam") == null \
		and _child_count_at(cash1, Vector3(1.635, 1.39, -2.35), true) == 0 \
		and cash1.get_node_or_null("CashDeskBoard") == null \
		and cash1.get_node_or_null("CashDeskBoardLabel") == null
	check(cash_lvl2_ok, "caisse niveau 2 : galon doré, liseré, 2 extrémités et second écran, sans arche ni panneau EXPRESS")
	var cash2_up := g.upgrade_cash_desk()
	await process_frame
	var cash2 := world.get_node_or_null("CashDeskExtras") as Node3D
	var cash2_id := cash2.get_instance_id() if cash2 != null else 0
	var board_lbl := cash2.get_node_or_null("CashDeskBoardLabel") as Label3D if cash2 != null else null
	var cash_lvl3_ok: bool = cash2_up and cash2 != null and cash2_id != cash1_id and not is_instance_valid(cash1) \
		and cash2.get_node_or_null("CashDeskGoldEdge") != null \
		and cash2.get_node_or_null("CashDeskLed") != null \
		and _child_count_at(cash2, Vector3(1.672, 0.51, -2.35), true) == 2 \
		and _child_count_at(cash2, Vector3(1.635, 1.39, -2.35), true) == 2 \
		and _child_count_at(cash2, Vector3(1.635, 1.73, -2.35), true) == 2 \
		and cash2.get_node_or_null("CashDeskArchBeam") != null \
		and cash2.get_node_or_null("CashDeskArchLed") != null \
		and cash2.get_node_or_null("CashDeskArchStar") != null \
		and cash2.get_node_or_null("CashDeskBoardFrame") != null \
		and cash2.get_node_or_null("CashDeskBoard") != null \
		and board_lbl != null and board_lbl.text == "EXPRESS" \
		and _root_child_count(world, "CashDeskExtras") == 1
	check(cash_lvl3_ok, "caisse niveau 3 : arche dorée (2 poteaux + 2 lampes), panneau EXPRESS et étoile ; ancien extra remplacé sans doublon")
	# Enseigne de la boutique : une étoile dorée par niveau (4 barres + cœur lumineux par étoile),
	# ailes dorées dès le niveau 4, couronne à 5 pointes et gemme au niveau 6.
	check(world.get_node_or_null("ShopLevelExtras") == null and g.shop_level_index == 0, "enseigne niveau 1 (Garage) : aucun extra construit")
	var stars_ok := true
	var wings_ok := true
	var crown_ok := true
	for lvl in range(1, 7):
		if not g.upgrade_shop():
			stars_ok = false
			wings_ok = false
			crown_ok = false
			break
		await process_frame
		var ext := world.get_node_or_null("ShopLevelExtras") as Node3D
		if ext == null:
			stars_ok = false
			continue
		var star_xs := _sign_star_xs(ext)
		var star_meshes := _sign_star_mesh_count(ext)
		var wing_boxes := 0
		var wing_lights := 0
		var crown_spikes := 0
		for ch in ext.get_children():
			if not (ch is MeshInstance3D):
				continue
			var mi := ch as MeshInstance3D
			var mp: Vector3 = mi.position
			if absf(mp.z + 0.06) <= 0.005 and absf(mi.rotation_degrees.z) > 1.0:
				wing_boxes += 1
			if absf(mp.z + 0.08) <= 0.005 and absf(mp.y - 0.30) <= 0.01 and absf(mp.x) > 2.7:
				wing_lights += 1
			if absf(mp.z + 0.14) <= 0.005 and mi.mesh is CylinderMesh and absf(mp.y - 0.70) > 0.02:
				crown_spikes += 1
		var crest_ok: bool = ext.get_node_or_null("ShopSignGoldCrest") != null and _child_count_at(ext, Vector3(2.46, 0.60, -0.10), true) == 2
		if star_xs.size() != lvl or star_meshes != lvl * 5 or not crest_ok or _root_child_count(world, "ShopLevelExtras") != 1:
			stars_ok = false
			print("  enseigne niveau %d : étoiles=%d maillages=%d crête=%s" % [lvl, star_xs.size(), star_meshes, str(crest_ok)])
		if wing_boxes != (6 if lvl >= 4 else 0) or wing_lights != (2 if lvl >= 4 else 0):
			wings_ok = false
			print("  enseigne niveau %d : ailes=%d lampes=%d" % [lvl, wing_boxes, wing_lights])
		var crown_base := ext.get_node_or_null("ShopCrownBase")
		var crown_gem := _child_count_at(ext, Vector3(0, 0.88, -0.20)) == 1
		if lvl >= 6:
			if crown_base == null or crown_spikes != 5 or not crown_gem:
				crown_ok = false
				print("  enseigne niveau %d : couronne=%s pointes=%d gemme=%s" % [lvl, str(crown_base != null), crown_spikes, str(crown_gem)])
		elif crown_base != null or crown_spikes != 0 or crown_gem:
			crown_ok = false
			print("  enseigne niveau %d : couronne présente trop tôt" % lvl)
	check(stars_ok and g.shop_level_index == 6, "enseigne : une étoile dorée par niveau de boutique (1 à 6), corniche et fanions dorés à chaque niveau")
	check(wings_ok and g.shop_level_index == 6, "enseigne : ailes dorées (3 par côté + 2 lampes) à partir du niveau 4, absentes avant")
	check(crown_ok and g.shop_level_index == 6, "enseigne : couronne à 5 pointes et gemme au niveau 6, absente aux niveaux inférieurs")
	# Modules de pièce : badge « NIV. n » flottant, socle doré et équipement au niveau 2 puis 3.
	var rec_unlock := g.unlock_room("reception")
	var buy_counter := g.purchase_room_item("reception", "reception_counter")
	var buy_seats := g.purchase_room_item("reception", "reception_seats")
	await process_frame
	var rec_root := world.room_nodes.get("reception") as Node3D
	var counter1 := rec_root.get_node_or_null("Item_reception_counter") as Node3D if rec_root != null else null
	var seats1 := rec_root.get_node_or_null("Item_reception_seats") as Node3D if rec_root != null else null
	var mod_base_ok: bool = rec_unlock and buy_counter and buy_seats and counter1 != null and seats1 != null \
		and counter1.get_node_or_null("ShopCounter") != null \
		and counter1.get_node_or_null("UpgradeBadge") == null and counter1.get_node_or_null("UpgradePlinth") == null \
		and seats1.get_node_or_null("UpgradeBadge") == null and seats1.get_node_or_null("UpgradePlinth") == null
	check(mod_base_ok, "modules niveau 1 : comptoir et zone d'attente achetés sans socle doré ni badge")
	var up_counter2 := g.upgrade_room_item("reception", "reception_counter")
	var up_seats2 := g.upgrade_room_item("reception", "reception_seats")
	await process_frame
	var rec_root2 := world.room_nodes.get("reception") as Node3D
	var counter2 := rec_root2.get_node_or_null("Item_reception_counter") as Node3D if rec_root2 != null else null
	var seats2 := rec_root2.get_node_or_null("Item_reception_seats") as Node3D if rec_root2 != null else null
	var badge_c2 := counter2.get_node_or_null("UpgradeBadge") as Label3D if counter2 != null else null
	var badge_s2 := seats2.get_node_or_null("UpgradeBadge") as Label3D if seats2 != null else null
	var mod_lvl2_ok: bool = up_counter2 and up_seats2 and counter2 != null and seats2 != null \
		and badge_c2 != null and badge_c2.text == "NIV. 2" and badge_c2.billboard == BaseMaterial3D.BILLBOARD_ENABLED \
		and badge_s2 != null and badge_s2.text == "NIV. 2" \
		and _child_text_count(counter2, "NIV. 2") == 1 and _child_text_count(seats2, "NIV. 2") == 1 \
		and counter2.scale.is_equal_approx(Vector3.ONE * 1.04) and seats2.scale.is_equal_approx(Vector3.ONE * 1.04) \
		and counter2.get_node_or_null("UpgradePlinth") != null and seats2.get_node_or_null("UpgradePlinth") != null \
		and counter2.get_node_or_null("UpgradeCounterSocle") != null and counter2.get_node_or_null("UpgradeCounterPost") != null \
		and _child_count_box_height(counter2, 0.60) == 4 and _child_count_box_height(counter2, 0.74) == 0 \
		and seats2.get_node_or_null("UpgradeArmrest") != null and seats2.get_node_or_null("UpgradeCrest") != null \
		and seats2.get_node_or_null("UpgradeChairCrown") == null \
		and counter2.get_node_or_null("UpgradeCounterSign") == null and counter2.get_node_or_null("UpgradeCounterSignLabel") == null \
		and _root_child_count(world.rooms_root, "Room_reception") == 1
	check(mod_lvl2_ok, "module niveau 2 : badge « NIV. 2 » (comptoir et zone d'attente), socle doré, 4 colonnes au comptoir, accoudoirs et dossier rehaussé, sans enseigne ACCUEIL")
	var up_counter3 := g.upgrade_room_item("reception", "reception_counter")
	var up_seats3 := g.upgrade_room_item("reception", "reception_seats")
	await process_frame
	var rec_root3 := world.room_nodes.get("reception") as Node3D
	var counter3 := rec_root3.get_node_or_null("Item_reception_counter") as Node3D if rec_root3 != null else null
	var seats3 := rec_root3.get_node_or_null("Item_reception_seats") as Node3D if rec_root3 != null else null
	var badge_c3 := counter3.get_node_or_null("UpgradeBadge") as Label3D if counter3 != null else null
	var badge_s3 := seats3.get_node_or_null("UpgradeBadge") as Label3D if seats3 != null else null
	var sign_lbl := counter3.get_node_or_null("UpgradeCounterSignLabel") as Label3D if counter3 != null else null
	var mod_lvl3_ok: bool = up_counter3 and up_seats3 and counter3 != null and seats3 != null \
		and badge_c3 != null and badge_c3.text == "NIV. 3" and badge_s3 != null and badge_s3.text == "NIV. 3" \
		and _child_text_count(counter3, "NIV. 3") == 1 and _child_text_count(seats3, "NIV. 3") == 1 \
		and _child_text_count(counter3, "ACCUEIL") == 1 \
		and counter3.scale.is_equal_approx(Vector3.ONE * 1.08) and seats3.scale.is_equal_approx(Vector3.ONE * 1.08) \
		and _child_count_box_height(counter3, 0.74) == 4 and _child_count_box_height(counter3, 0.60) == 0 \
		and counter3.get_node_or_null("UpgradeCounterSocle") != null and counter3.get_node_or_null("UpgradeCounterSocleLed") != null \
		and counter3.get_node_or_null("UpgradeCounterSignFrame") != null and counter3.get_node_or_null("UpgradeCounterSign") != null \
		and sign_lbl != null and sign_lbl.text == "ACCUEIL" and absf(sign_lbl.rotation_degrees.y - 180.0) < 0.01 \
		and seats3.get_node_or_null("UpgradeChairCrown") != null and seats3.get_node_or_null("UpgradeCrest") != null \
		and _root_child_count(world.rooms_root, "Room_reception") == 1
	check(mod_lvl3_ok, "module niveau 3 : badge « NIV. 3 », colonnes plus hautes et enseigne « ACCUEIL » au comptoir, couronne dorée sur la zone d'attente")
	# Établis : équipements de palier visibles (Tier1Gear..Tier5Gear) mis à jour en place par le monde.
	var bv0 := world.bench_visuals.get("bench_1") as BenchVisual
	var bench_ok: bool = bv0 != null and bv0._tier_idx == 0 and bv0.tier_extras.is_empty() \
		and bv0.get_node_or_null("Tier1Gear") == null \
		and bv0.label_node != null and bv0.label_node.text == "Établi 1\n%s" % str(g.c.bench_tiers[0].name) \
		and bv0.tier_mat.albedo_color.is_equal_approx(g.c.bench_tiers[0].color) \
		and world.benches_root.get_child_count() == 1
	check(bench_ok, "établi palier 1 (Basique) : aucun équipement de palier, nom et couleur du palier appliqués")
	var bench_tiers_ok := true
	var bench_same_node := true
	for tier_idx in range(1, g.c.bench_tiers.size()):
		if not g.upgrade_workbench("bench_1"):
			bench_tiers_ok = false
			break
		await process_frame
		var bv := world.bench_visuals.get("bench_1") as BenchVisual
		if bv == null or bv._tier_idx != tier_idx:
			bench_tiers_ok = false
			continue
		if bv != bv0:
			bench_same_node = false
		var tdef: Dictionary = g.c.bench_tiers[tier_idx]
		if bv.label_node == null or bv.label_node.text != "Établi 1\n%s" % str(tdef.name) or not bv.tier_mat.albedo_color.is_equal_approx(tdef.color):
			bench_tiers_ok = false
		for k in range(1, g.c.bench_tiers.size()):
			var gear := bv.get_node_or_null("Tier%dGear" % k) as Node3D
			if gear == null or gear.visible != (k <= tier_idx):
				bench_tiers_ok = false
				print("  établi palier %d : Tier%dGear=%s" % [tier_idx, k, str(gear != null and gear.visible)])
	check(bench_tiers_ok and bench_same_node and g.bench_tier_index("bench_1") == g.c.bench_tiers.size() - 1 and world.benches_root.get_child_count() == 1, "établi : un équipement de plus visible à chaque palier (Tier1Gear..Tier5Gear), couleur et nom du palier mis à jour en place")
	# Reconstruction après « Nouvelle partie » (game_reset) : les visuels de niveau sont démontés,
	# les nœuds recréés proprement, puis les améliorations les reconstruisent.
	var old_cash := world.get_node_or_null("CashDeskExtras")
	var old_stars := world.get_node_or_null("ShopLevelExtras")
	var old_room := world.room_nodes.get("reception") as Node3D
	var old_bench := world.bench_visuals.get("bench_1") as BenchVisual
	var old_room_id := old_room.get_instance_id() if old_room != null else 0
	var old_bench_id := old_bench.get_instance_id() if old_bench != null else 0
	g.start_fresh(false)
	await process_frame
	await process_frame
	var reset_room := world.room_nodes.get("reception") as Node3D
	var reset_bench := world.bench_visuals.get("bench_1") as BenchVisual
	var reset_ok: bool = g.shop_level_index == 0 and g.cash_desk_level == 0 and g.bench_tier_index("bench_1") == 0 \
		and world.get_node_or_null("CashDeskExtras") == null and not is_instance_valid(old_cash) \
		and world.get_node_or_null("ShopLevelExtras") == null and not is_instance_valid(old_stars) \
		and reset_room != null and reset_room.get_instance_id() != old_room_id and not is_instance_valid(old_room) \
		and str(reset_room.name) == "Room_reception" \
		and reset_room.find_child("LockedFloorMarking", true, false) != null \
		and reset_room.get_node_or_null("Item_reception_counter") == null \
		and _root_child_count(world.rooms_root, "Room_reception") == 1 and world.rooms_root.get_child_count() == world.room_nodes.size() \
		and reset_bench != null and reset_bench.get_instance_id() != old_bench_id and not is_instance_valid(old_bench) \
		and reset_bench._tier_idx == 0 and reset_bench.tier_extras.is_empty() \
		and reset_bench.get_node_or_null("Tier1Gear") == null \
		and reset_bench.label_node != null and reset_bench.label_node.text == "Établi 1\n%s" % str(g.c.bench_tiers[0].name) \
		and world.benches_root.get_child_count() == 1 and world.bench_visuals.size() == 1
	check(reset_ok, "game_reset : extras de caisse et étoiles retirés, Accueil reconstruit verrouillé (Room_reception), établi recréé au palier 1 sans équipement, sans nœud fantôme")
	g.add_full_money()
	g.add_full_reputation()
	var rebuild_up_ok := g.upgrade_shop() and g.upgrade_shop()
	await process_frame
	var stars_re := world.get_node_or_null("ShopLevelExtras") as Node3D
	var stars_re_ok: bool = _sign_star_xs(stars_re).size() == 2 and _sign_star_mesh_count(stars_re) == 10
	var re_unlock := g.unlock_room("reception")
	var re_buy := g.purchase_room_item("reception", "reception_counter")
	var re_cash := g.upgrade_cash_desk() and g.upgrade_cash_desk()
	await process_frame
	var rec_desk := world.room_nodes.get("reception") as Node3D
	var counter_desk := rec_desk.get_node_or_null("Item_reception_counter") as Node3D if rec_desk != null else null
	var desk_link_ok: bool = re_cash and counter_desk != null \
		and counter_desk.find_child("UpgradeCounterGlassBeam", true, false) != null \
		and counter_desk.find_child("UpgradeCounterArchBeam", true, false) != null \
		and counter_desk.get_node_or_null("UpgradeBadge") == null
	check(desk_link_ok, "caisse → comptoir d'Accueil : améliorer la caisse reconstruit le comptoir acheté (cadre vitré doré puis arche dorée), sans ajouter de badge de module")
	var re_bench := g.upgrade_workbench("bench_1") and g.upgrade_workbench("bench_1")
	var re_counter := g.upgrade_room_item("reception", "reception_counter") and g.upgrade_room_item("reception", "reception_counter")
	await process_frame
	await process_frame
	var rec_re := world.room_nodes.get("reception") as Node3D
	var counter_re := rec_re.get_node_or_null("Item_reception_counter") as Node3D if rec_re != null else null
	var badge_re := counter_re.get_node_or_null("UpgradeBadge") as Label3D if counter_re != null else null
	var bench_re := world.bench_visuals.get("bench_1") as BenchVisual
	var cash_re := world.get_node_or_null("CashDeskExtras") as Node3D
	var tier3_gear := bench_re.get_node_or_null("Tier3Gear") as Node3D if bench_re != null else null
	var rebuild_ok: bool = rebuild_up_ok and stars_re_ok and re_unlock and re_buy and re_cash and re_bench and re_counter \
		and rec_re != null and counter_re != null and badge_re != null and badge_re.text == "NIV. 3" \
		and counter_re.get_node_or_null("UpgradeCounterSignLabel") != null \
		and cash_re != null and cash_re.get_node_or_null("CashDeskArchBeam") != null \
		and bench_re != null and bench_re._tier_idx == 2 and tier3_gear != null and not tier3_gear.visible \
		and _root_child_count(world, "CashDeskExtras") == 1 and _root_child_count(world, "ShopLevelExtras") == 1 \
		and world.benches_root.get_child_count() == 1 and _root_child_count(world.rooms_root, "Room_reception") == 1
	check(rebuild_ok, "game_reset puis améliorations : étoiles (niveau 2), arche de caisse, badge « NIV. 3 » et équipements d'établi (palier 3) reconstruits, sans doublon")
	world.queue_free()
	await process_frame
	g.queue_free()
	await process_frame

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
	var markers_ok := glb_names.size() >= 9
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
		if str(room.id) == "main_workshop":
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
		if str(room.id) != "main_workshop" and not bool(room.exterior):
			g.unlocked_rooms[str(room.id)] = true
	world._sync_rooms(true)
	await process_frame
	var unlocked_ok := true
	for room in g.c.rooms:
		if str(room.id) == "main_workshop" or bool(room.exterior):
			continue
		var room_root: Node3D = world.room_nodes.get(room.id)
		if room_root == null:
			unlocked_ok = false
			continue
		var bb := _room_mesh_aabb(room_root)
		if bb.size.x > 14.05 or bb.size.z > 8.05 or absf(bb.position.x + 7.0) > 0.05 or absf(bb.position.z + 4.0) > 0.05:
			unlocked_ok = false
	check(unlocked_ok, "repli : 8 coques TV Empire débloquées strictement dans 14 × 8 m (jointives, sans liseré)")
	# Décor des pièces et extérieur : GLB des jeux décompilés et écrans Empire TV présents.
	var decor_games := {}
	var empire_screens := 0
	for room in g.c.rooms:
		if str(room.id) == "main_workshop" or bool(room.exterior):
			continue
		var room_root: Node3D = world.room_nodes.get(room.id)
		if room_root == null:
			continue
		for node in room_root.find_children("*", "Node3D", true, false):
			var src := str(node.get_meta("apk_source", ""))
			if src.contains(":"):
				decor_games[src.get_slice(":", 0)] = true
			if str(node.name).begins_with("ApkScreen_"):
				empire_screens += 1
	for node in world.exterior_root.find_children("*", "Node3D", true, false):
		var src_ext := str(node.get_meta("apk_source", ""))
		if src_ext.contains(":"):
			decor_games[src_ext.get_slice(":", 0)] = true
	check(decor_games.has("hotel") and decor_games.has("police") and decor_games.has("tv") and decor_games.has("chief") and empire_screens >= 3, "décor pièces et extérieur : GLB Hotel, Idle Police, TV Empire, Police Chief et %d écrans Empire TV" % empire_screens)
	# Repli d'un GLB APK manquant : la table de pause reste construite en Kenney,
	# et les deux chaises basculent sur les chaises Kenney.
	var apk_saved_scene_cache: Dictionary = ApkAssetLibrary._scene_cache.duplicate()
	var apk_saved_missing: Dictionary = ApkAssetLibrary._missing.duplicate()
	var item_def := {"id": "break_table", "type": "table", "color": Color(0.45, 0.38, 0.28), "scale": Vector3(1, 1, 1)}
	for absent in ["hotel:h1_rte_chair", "hotel:h1_rte_table"]:
		ApkAssetLibrary._scene_cache.erase(absent)
		ApkAssetLibrary._missing["model:" + absent] = true
	var fallback_table: Node3D = world._create_room_item_prop(item_def)
	var fallback_apk := 0
	for node in fallback_table.find_children("*", "Node3D", true, false):
		if node.has_meta("apk_height"):
			fallback_apk += 1
	var table_fallback_ok: bool = fallback_table.get_child_count() >= 1 and fallback_apk == 0
	fallback_table.free()
	ApkAssetLibrary._scene_cache = apk_saved_scene_cache.duplicate()
	ApkAssetLibrary._missing = apk_saved_missing.duplicate()
	ApkAssetLibrary._scene_cache.erase("hotel:h1_rte_chair")
	ApkAssetLibrary._missing["model:hotel:h1_rte_chair"] = true
	var fallback_chairs: Node3D = world._create_room_item_prop(item_def)
	var chairs_fallback_ok: bool = fallback_chairs.get_child_count() == 3 and fallback_chairs.get_child(0).name == "ApkBoxed"
	fallback_chairs.free()
	ApkAssetLibrary._scene_cache = apk_saved_scene_cache
	ApkAssetLibrary._missing = apk_saved_missing
	check(table_fallback_ok and chairs_fallback_ok, "repli mobilier APK manquant : table de pause et 2 chaises remplacées par Kenney (glb absent)")
	world.queue_free()
	g.queue_free()
	await process_frame
	SculptaAssetLibrary._missing = saved_missing
	SculptaAssetLibrary._scene_cache = saved_cache
