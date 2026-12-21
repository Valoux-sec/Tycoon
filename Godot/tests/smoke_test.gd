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
	_test_express_orders()
	_test_audit_regressions()
	_test_tycoon_meta()
	await _test_world_and_hud()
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
	g.ops.objective_target = 999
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
	p.ops.objective_target = 999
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
	g.ops.objective_target = 5
	g.ops.objective_progress = 5
	g._complete_objective()
	check(absf(g.money - before_obj_money - 150.0) < 0.01, "objectif : +150 €")
	check(absf(g.reputation - before_obj_rep - 20.0) < 0.01, "objectif : +20 réputation")
	check(int(g.ops.objective_target) == 5 and int(g.ops.objective_progress) == 0, "objectif : cible 5 conservée et progression remise à zéro")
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
	w.ops.objective_target = 999
	var dev0: Dictionary = w.c.devices[0]
	w._report_repair_operations(dev0, 0.80, 0.0, str(dev0.id))
	check(int(w.ops.pending_warranty) == 1, "avis très bas : retour sous garantie déclenché")
	var w2 := TycoonGame.new()
	w2.setup(405)
	w2.start_fresh(false)
	w2.ops.objective_target = 999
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
	check(hud.level_label.text == "2" and hud.level_caption.text.contains("+%d %% VITESSE" % hud_step_pct) and hud.level_caption.get_theme_font_size("font_size") >= GameHUD.LEVEL_CAPTION_FONT_SIZE and hud.xp_bar.custom_minimum_size.y >= GameHUD.XP_BAR_HEIGHT and hud.level_chip.custom_minimum_size.x >= GameHUD.LEVEL_CHIP_MIN_WIDTH and hud.level_chip.mouse_filter == Control.MOUSE_FILTER_STOP and hud.level_label.tooltip_text.contains("+%d %%" % hud_step_pct) and hud.xp_bar.tooltip_text.contains("+%d %%" % hud_step_pct) and hud.xp_bar.tooltip_text.contains("XP avant le niveau 3"), "HUD : niveau 2, bonus +%d %% et jauge XP lisibles" % hud_step_pct)
	g.level = TycoonGame.PLAYER_LEVEL_MAX
	g.xp = TycoonGame.XP_PER_LEVEL * (TycoonGame.PLAYER_LEVEL_MAX - 1)
	hud._refresh_top_bar()
	var hud_caption_margin := hud.level_chip.custom_minimum_size.x - 2.0 * GameHUD.LEVEL_CHIP_PAD_X - hud.level_caption.get_combined_minimum_size().x
	check(int(hud.xp_bar.value) == TycoonGame.XP_PER_LEVEL and hud.level_caption.text.contains("MAX") and hud.level_caption.text.contains("+%d %% VITESSE" % hud_max_pct) and hud_caption_margin >= 6.0 and hud.xp_bar.tooltip_text.contains("Niveau max") and hud.xp_bar.tooltip_text.contains("+%d %%" % hud_max_pct), "HUD : niveau maximum, bonus +%d %% et barre XP pleine affichés (marge libellé %.0f px)" % [hud_max_pct, hud_caption_margin])
	g.level = 1
	g.xp = 0
	hud._refresh_top_bar()
	world.room_clicked.connect(hud.open_room)
	g.world_attached = true
	# Le serveur headless ouvre une fenêtre carrée : rapport 9:16 forcé pour tester le HUD en 720×1280.
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await process_frame
	hud.level_chip.mouse_entered.emit()
	check(hud.level_tip.visible and hud.level_tip_label.text == hud.level_label.tooltip_text and hud.level_tip_label.autowrap_mode != TextServer.AUTOWRAP_OFF and hud.level_tip.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.level_label.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.xp_bar.mouse_filter == Control.MOUSE_FILTER_IGNORE, "HUD : survol de la pastille → infobulle niveau intégrée, sans infobulle native")
	var hud_move := InputEventMouseMotion.new()
	hud_move.position = hud.xp_bar.get_global_rect().get_center() - hud.level_chip.get_global_rect().position
	hud.level_chip.gui_input.emit(hud_move)
	await process_frame
	var hud_tip_rect := hud.level_tip.get_global_rect()
	var hud_top_rect := hud.top_bar.get_global_rect()
	check(hud.level_tip.visible and hud.level_tip_label.text == hud.xp_bar.tooltip_text and hud.level_tip_label.text.contains("XP avant le niveau 2") and hud_tip_rect.position.y >= hud_top_rect.end.y and hud_tip_rect.position.x >= hud_top_rect.position.x and hud_tip_rect.end.x <= hud_top_rect.end.x, "HUD : mouvement sur la barre XP → infobulle XP sous la barre supérieure et sans débordement (y=%.0f, x=%.0f..%.0f)" % [hud_tip_rect.position.y, hud_tip_rect.position.x, hud_tip_rect.end.x])
	g.level = TycoonGame.PLAYER_LEVEL_MAX
	g.xp = TycoonGame.XP_PER_LEVEL * (TycoonGame.PLAYER_LEVEL_MAX - 1)
	hud._refresh_top_bar()
	check(hud.level_tip.visible and hud.level_tip_label.text == hud.xp_bar.tooltip_text and hud.level_tip_label.text.contains("Niveau max"), "HUD : infobulle XP actualisée au niveau maximum")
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
	var hud_top_children_ok := true
	var hud_header_col: Node = hud.top_bar.get_child(0).get_child(0)
	for ch in hud_header_col.get_children():
		if ch is Control:
			var hr: Rect2 = (ch as Control).get_global_rect()
			if hr.position.x < hud_top_rect.position.x - 0.5 or hr.end.x > hud_top_rect.end.x + 0.5 or hr.position.y < hud_top_rect.position.y - 0.5 or hr.end.y > hud_top_rect.end.y + 0.5:
				hud_top_children_ok = false
	check(hud_top_children_ok, "HUD : barre supérieure sans débordement en format vertical 720×1280")
	check(hud_header_col.get_child_count() == 2 and hud.top_bar.get_node_or_null("HeaderResources") == null and hud_header_col.get_node_or_null("HeaderResources") != null and hud_header_col.get_node_or_null("HeaderActions") != null, "HUD : en-tête vertical en deux pastilles (ressources au-dessus, actions en dessous)")
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	await process_frame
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
	check(hud_help_open and hud_help_hidden_by_menu, "HUD : panneau d'aide repliable ouvert par AIDE ? et masqué à l'ouverture du menu")
	check(not hud.help_popup.visible and not hud.room_panel.visible, "HUD : Échap ferme le panneau d'aide")
	# Dock d'action mobile : 4 grandes tuiles, visible au repos, masqué par les panneaux.
	check(hud.bottom_dock != null and hud.bottom_dock.visible and hud.dock_buttons.size() == 4 and hud.dock_buttons.has("shop") and hud.dock_buttons.has("place") and hud.dock_buttons.has("grid") and hud.dock_buttons.has("help"), "HUD : dock d'action à 4 tuiles visible au repos")
	hud._set_menu_open(true)
	var dock_hidden_menu: bool = not hud.bottom_dock.visible
	hud._set_menu_open(false)
	check(dock_hidden_menu and hud.bottom_dock.visible, "HUD : dock masqué par le menu puis réaffiché")
	hud.open_room("main_workshop")
	await process_frame
	var dock_hidden_room: bool = not hud.bottom_dock.visible
	hud._close_room_panel()
	await process_frame
	check(dock_hidden_room and hud.bottom_dock.visible, "HUD : dock masqué pendant l'inspection d'une pièce puis réaffiché")
	hud._on_dock_shop_pressed()
	await process_frame
	var dock_shop_ok: bool = hud.menu_open and hud.active_tab == "shop" and not hud.bottom_dock.visible
	hud._set_menu_open(false)
	check(dock_shop_ok, "HUD : tuile BOUTIQUE ouvre l'onglet boutique")
	hud._on_dock_place_pressed()
	await process_frame
	var dock_place_ok: bool = hud.menu_open and hud.active_tab == "placement"
	hud._set_menu_open(false)
	check(dock_place_ok, "HUD : tuile PLACER ouvre l'onglet placement")
	var grid_before: bool = g.grid_debug_visible
	hud._on_dock_grid_pressed()
	await process_frame
	var grid_toggled: bool = g.grid_debug_visible != grid_before
	hud._on_dock_grid_pressed()
	await process_frame
	check(grid_toggled and g.grid_debug_visible == grid_before and hud._dock_grid_active == g.grid_debug_visible, "HUD : tuile GRILLE bascule la grille logique (F9)")
	var help_before: bool = hud.help_popup != null and hud.help_popup.visible
	hud._on_dock_help_pressed()
	var help_opened: bool = hud.help_popup != null and hud.help_popup.visible != help_before
	hud._on_dock_help_pressed()
	check(help_opened and hud.help_popup.visible == help_before, "HUD : tuile AIDE ouvre et referme le panneau d'aide")
	var world_place_was: bool = world.begin_placement("cash_register")
	await process_frame
	var dock_hidden_place: bool = not hud.bottom_dock.visible and hud.placement_bar.visible
	if world.placement_manager != null and world.placement_manager.is_active():
		world.placement_manager.cancel_active()
	await process_frame
	check(world_place_was and dock_hidden_place and hud.bottom_dock.visible, "HUD : dock masqué pendant le placement puis réaffiché")
	hud._open_daily_popup()
	await process_frame
	var dock_hidden_daily: bool = hud.daily_popup != null and hud.daily_popup.visible and not hud.bottom_dock.visible
	hud._close_daily_popup()
	await process_frame
	check(dock_hidden_daily and hud.bottom_dock.visible, "HUD : dock masqué par le popup cadeau puis réaffiché")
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
	var expected_models := {"hotel": 18, "police": 17, "tv": 8, "chief": 5}
	for gk in expected_models.keys():
		var game_count := 0
		for k in reused_by_game.keys():
			if str(k).begins_with(str(gk) + ":"):
				game_count += 1
		if game_count != int(expected_models[gk]) or not reused_by_game.has("hotel:hq_construction_coffeemaker"):
			reused_ok = false
	if reused_by_game.size() != 48:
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
	# Carte épurée : socle unique, parvis, arbres APK rares ; aucune rue, aucun trafic.
	var clean_exterior: bool = world.vehicles.is_empty() and world.traffic_lights.is_empty() and world.pedestrians.is_empty() and world.pedestrians_root == null
	for old_node in ["MapGround", "MapGreenery", "MapStreet", "MapSkyline"]:
		if world.exterior_root.get_node_or_null(old_node) != null:
			clean_exterior = false
	var apk_trees := 0
	for node in world.exterior_root.find_children("*", "Node3D", true, false):
		if str(node.get_meta("apk_source", "")).begins_with("tv:tv_channel01_exterior_tree"):
			apk_trees += 1
	check(clean_exterior and world.exterior_root.get_node_or_null("MapBoard") != null and world.exterior_root.get_node_or_null("MapLawn") != null and apk_trees >= 6, "carte épurée : socle unique, pelouse et %d arbres APK, sans rue, trafic, piéton ni skyline" % apk_trees)
	check(world.room_nodes.has("storage") and world.room_nodes.has("parking_part_1"), "pièces construites (%d)" % world.room_nodes.size())
	check(world.seat_nodes.size() == 12, "12 chaises construites")
	var visible_seats := 0
	for n in world.seat_nodes:
		if n.visible:
			visible_seats += 1
	check(visible_seats == 3, "3 chaises visibles au départ")
	check(world.env.sky != null and world.sun != null, "ciel et soleil prêts")
	check(hud.money_label.text == "750 €", "HUD argent initial : %s" % hud.money_label.text)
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
	check(hud.left_col != null and not hud.left_col.visible, "cartes d'info masquées pendant l'inspection d'une pièce")
	check(world._focus_room_id == "main_workshop" and world._panel_inset > 0.0, "caméra cadrée sur l'atelier principal (décalée pour le panneau)")
	check(absf(world.cam_focus_target.z - 0.15) > 0.5, "cadrage décalé hors du panneau latéral")
	check(world.cam_zoom_target < 0.95, "zoom caméra ajusté (%.2f)" % world.cam_zoom_target)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	hud._unhandled_input(esc)
	await process_frame
	check(not hud.room_panel.visible and hud.left_col.visible and world._focus_room_id == "", "Échap ferme le panneau de pièce et rétablit la vue d'ensemble")
	hud.open_room("storage")
	await process_frame
	check(hud.room_title.text == "Réserve", "panneau pièce : titre Réserve (%s)" % hud.room_title.text)
	check(hud.room_icon != null and hud.room_icon.kind == "room_storage" and ApkAssetLibrary.icon_texture(hud.room_icon.kind) != null, "panneau pièce : pictogramme de la Réserve issu de TV Empire")
	check(hud.room_body.get_child_count() >= 3, "panneau pièce verrouillée : contenu affiché")
	g.add_full_money()
	g.add_full_reputation()
	g.upgrade_shop()
	g.upgrade_shop()
	await process_frame
	hud.open_room("storage")
	await process_frame
	hud._on_unlock_pressed("storage")
	await process_frame
	check(not g.unlocked_rooms.has("storage") and hud._room_armed == "unlock:storage", "déblocage de pièce : premier clic = armement, aucun débit")
	hud._on_unlock_pressed("storage")
	await process_frame
	check(g.unlocked_rooms.has("storage"), "Réserve débloquée via le panneau")
	check(world.room_nodes.has("storage") and is_instance_valid(world.room_nodes["storage"]), "pièce Réserve reconstruite dans le monde")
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
	check(not hud.room_panel.visible and not hud.left_col.visible and world._focus_room_id == "", "menu ouvert : panneau pièce fermé, widgets de gauche masqués et caméra revenue à la vue d'ensemble")
	for tab in ["shop", "workbenches", "employees", "training", "tools", "contracts", "system"]:
		hud._switch_tab(tab)
		await process_frame
		var expected: int = g.get_menu_rows(tab).size()
		check(expected > 0 and hud.rows_box.get_child_count() == expected, "onglet %s : %d lignes affichées" % [tab, hud.rows_box.get_child_count()])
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
	g.last_offline_summary = {"repairs": 12, "clients": 12, "money": 515.0, "reputation": 1.16, "contracts": 1, "xp": 67, "elapsed": 1800.0, "staffed_benches": 1, "extra_money": 95.0, "extra_rep": 0.2, "extra_xp": 19}
	hud._on_offline_report("test")
	await process_frame
	await process_frame
	check(hud.offline_popup.visible and hud.offline_body.get_child_count() >= 3 and hud.blocks_world_input() and hud.boost_button.focus_mode == Control.FOCUS_NONE, "HUD : popup bonus de retour affiché avec détails et décor non focusable")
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
	# ── Style Prison Empire Tycoon : missions, panneaux, employés, main pointeuse ──
	await process_frame
	await process_frame
	check(hud.objective_card != null and hud.express_card != null and hud.workshop_card != null and hud.express_card.visible and hud.workshop_card.visible, "HUD PET : trois cartes missions empilées (objectif, express, local)")
	check(ApkAssetLibrary.sprite_texture("prison_hand") != null and ApkAssetLibrary.sprite_texture("prison_money") != null and ApkAssetLibrary.sprite_texture("prison_people") != null and ApkAssetLibrary.sprite_texture("prison_guard") != null and ApkAssetLibrary.sprite_texture("prison_janitor") != null and ApkAssetLibrary.sprite_texture("prison_button_green") != null and ApkAssetLibrary.sprite_texture("prison_button_red") != null and ApkAssetLibrary.sprite_texture("prison_button_gold") != null and ApkAssetLibrary.sprite_texture("prison_button_grey") != null, "HUD PET : sprites réels de l'APK décompilé chargés (main, billet, portraits, boutons)")
	var export_cfg := FileAccess.get_file_as_string("res://export_presets.cfg")
	var export_sprites_ok := export_cfg != ""
	for sp in ["icon_hand", "icon_money", "icon_people", "icon_guard", "icon_janitor", "button_green", "button_red", "button_gold", "button_grey"]:
		if not export_cfg.contains("res://assets/apk/prison_empire/ui/sprites/" + sp + ".png"):
			export_sprites_ok = false
	check(export_sprites_ok, "export Windows : les 9 sprites PET décompilés du HUD sont inclus dans export_presets.cfg")
	var obj_sb := hud.objective_card.get_theme_stylebox("panel") as StyleBoxFlat
	check(obj_sb != null and obj_sb.bg_color.is_equal_approx(GameHUD.C_PET_NAVY) and obj_sb.border_color.is_equal_approx(GameHUD.C_PET_BLUE), "HUD PET : carte mission bleu nuit à bordure bleu clair")
	check(hud.stats_card != null and hud.stats_card.visible and hud.obj_sat != null and hud.help_btn != null and hud.home_btn != null, "HUD PET : statistiques et boutons d'aide conservés")
	g.ops.objective_progress = 5
	g._complete_objective()
	hud._refresh_objective()
	var green_sb := hud.objective_card.get_theme_stylebox("panel") as StyleBoxFlat
	check(green_sb != null and green_sb.bg_color.is_equal_approx(GameHUD.C_PET_GREEN) and hud.obj_ready_badge.visible and hud.obj_title_value.text == "Objectif atteint !", "HUD PET : objectif atteint → carte mission verte et badge RÉCUPÉRÉ")
	hud._objective_done_timer = 0.0
	hud._refresh_objective()
	var back_sb := hud.objective_card.get_theme_stylebox("panel") as StyleBoxFlat
	check(back_sb != null and back_sb.bg_color.is_equal_approx(GameHUD.C_PET_NAVY) and not hud.obj_ready_badge.visible, "HUD PET : retour à la carte bleu nuit après la récompense")
	g.express_slots[0] = g._express_waiting_slot(25.0)
	hud._refresh_objective()
	var wait_sb := hud.express_card.get_theme_stylebox("panel") as StyleBoxFlat
	check(hud.express_count.text == "—" and hud.express_timer.text == "00:25" and wait_sb != null and wait_sb.bg_color.is_equal_approx(GameHUD.C_PET_CARD), "HUD PET : commande express en recharge → carte secondaire bleu nuit et compte à rebours")
	# Main pointeuse du tutoriel sur la tuile BOUTIQUE.
	var tutorial_on: bool = hud.tutorial_layer != null and hud.tutorial_layer.visible and hud.tutorial_hand != null and hud.tutorial_hand.visible and hud.tutorial_hint != null and hud.tutorial_hint.visible
	var shop_tile := hud.dock_buttons["shop"]["button"] as Control
	check(tutorial_on and hud.tutorial_target == shop_tile and hud.tutorial_hand.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.tutorial_layer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "tutoriel PET : main pointeuse et bulle affichées sur la tuile BOUTIQUE sans bloquer les clics")
	var hand_tex := hud.tutorial_hand.pet_texture()
	check(hand_tex != null and str(hand_tex.resource_path).ends_with("icon_hand.png"), "tutoriel PET : main pointeuse = sprite réel icon_hand.png (APK décompilé)")
	await process_frame
	var shop_rect := shop_tile.get_global_rect()
	var hand_rect := hud.tutorial_hand.get_global_rect()
	check(hand_rect.get_center().x > shop_rect.get_center().x and hand_rect.intersects(shop_rect) and hand_rect.end.y <= hud.root.get_global_rect().end.y + 0.5, "tutoriel PET : main bleue positionnée à droite de la tuile et dans l'écran")
	hud._on_dock_shop_pressed()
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
	check(wb_badge != null and wb_badge.text == "x1" and ch_badge != null and ch_badge.text == "+", "panneau PET : badges x1 vert (installé) et + orange (à installer)")
	var buy_btn := hud.room_buy_button
	var buy_action := buy_btn.find_child("ActionLabel", true, false) as Label if buy_btn != null else null
	var buy_price := buy_btn.find_child("PriceLabel", true, false) as Label if buy_btn != null else null
	check(buy_btn != null and not buy_btn.disabled and buy_action != null and buy_action.text == "INSTALLER" and buy_price != null and buy_price.text == "250 €" and _pet_button_ok(buy_btn, "button_green.png", GameHUD.C_PET_GREEN), "panneau PET : fiche avec gros bouton vert chiffré INSTALLER 250 € (texture décompilée)")
	var plant_tab := hud.room_tabs.get("plant") as Button
	var had_plant_tab := plant_tab != null
	if had_plant_tab:
		plant_tab.pressed.emit()
	await process_frame
	var locked_action := hud.room_buy_button.find_child("ActionLabel", true, false) as Label if hud.room_buy_button != null else null
	check(had_plant_tab and hud.room_buy_button != null and hud.room_buy_button.disabled and locked_action != null and locked_action.text == "VERROUILLÉ" and hud._room_selected_item == "plant", "panneau PET : clic sur un onglet non débloqué → fiche affichée avec bouton verrouillé")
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
	hud._close_room_panel()
	await process_frame
	# Panneau verrouillé : bouton DÉBLOQUER chiffré, puis vert quand les conditions sont remplies.
	hud.open_room("storage")
	await process_frame
	await process_frame
	var unlock_btn := hud.room_body.find_child("RoomUnlockButton", true, false) as Button
	var unlock_action := unlock_btn.find_child("ActionLabel", true, false) as Label if unlock_btn != null else null
	var unlock_price := unlock_btn.find_child("PriceLabel", true, false) as Label if unlock_btn != null else null
	check(unlock_btn != null and unlock_btn.disabled and unlock_action != null and unlock_action.text == "DÉBLOQUER" and unlock_price != null and unlock_price.text.contains("1 200"), "panneau PET : pièce verrouillée → bouton DÉBLOQUER chiffré (désactivé sans conditions)")
	g.reputation = 500.0
	g.money = 10000.0
	g.upgrade_shop()
	g.upgrade_shop()
	hud._refresh_all()
	await process_frame
	await process_frame
	var ready_btn := hud.room_body.find_child("RoomUnlockButton", true, false) as Button
	check(ready_btn != null and not ready_btn.disabled and _pet_button_ok(ready_btn, "button_green.png", GameHUD.C_PET_GREEN), "panneau PET : conditions remplies → bouton vert chiffré DÉBLOQUER actif (texture décompilée)")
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
		if str(ch.name) == "LockIcon":
			continue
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
	var markers_ok := glb_names.size() >= 17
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
