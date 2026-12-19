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

func _run() -> void:
	print("=== Smoke test — Electronics Repair Tycoon (Godot) ===")
	_clean_saves()
	_test_pure_simulation()
	_test_save_load()
	_test_progression_and_actions()
	_test_express_orders()
	await _test_world_and_hud()
	_clean_saves()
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

func _test_save_load() -> void:
	print("[2] Sauvegarde / chargement")
	var save_path := TycoonGame.SAVE_PATH
	_clean_saves()
	var g := TycoonGame.new()
	g.setup(101)
	g.start_fresh(false)
	g.money = 4321.5
	g.reputation = 42.25
	g.xp = 260
	g.level = 3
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
	check(g2.xp == 260 and g2.level == 3, "XP / niveau restaurés (%d / %d)" % [g2.xp, g2.level])
	check(g2.repairs_completed == 17 and g2.clients_served == 19, "statistiques restaurées")
	check(g2.time_of_day == "dusk" and g2.weather_mask == 3, "heure et météo restaurées")
	check(g2.completed_trainings.has("training_android") and g2.purchased_ids.has("tool_screwdriver"), "achats / formations restaurés")
	check(g2.unlocked_rooms.has("storage") and g2.room_items.get("main_workshop", {}).has("chair"), "pièces et équipements restaurés")
	check(g2.bench_levels.has("bench_2") and int(g2.bench_levels["bench_2"]) == 1, "établi 2 niveau 1 restauré")
	check(g2.contracts_active.has("contract_start") and int(g2.contracts_active["contract_start"].progress) == 7, "contrat actif restauré")
	check(g2.contracts_completed.has("contract_tablets") and not g2.contracts_active.has("contract_tablets"), "contrat terminé non rechargé comme actif")
	check(str(g2.bench_staff.get("bench_1", "")) == TycoonGame.FREE_AGENT, "gérant gratuit réassigné sans technicien")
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
	g3.delete_save_files()
	check(not FileAccess.file_exists(save_path), "fichiers de sauvegarde nettoyés")
	g.free()
	g2.free()
	g3.free()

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
	check(g.unlock_room("storage"), "déblocage de la Réserve")
	check(g.unlocked_rooms.has("storage"), "Réserve débloquée")
	check(g.purchase_room_item("storage"), "achat de la première installation de la Réserve")
	check(g.room_items.get("storage", {}).has("storage_shelves"), "étagères de stockage installées")
	var benches_before := g.bench_levels.size()
	check(g.purchase_workbench(), "achat d'un nouvel établi (bench_2)")
	check(g.bench_levels.size() == benches_before + 1 and g.bench_levels.has("bench_2"), "bench_2 présent")
	check(g.hire_technician("tech_intern"), "embauche d'un technicien stagiaire")
	check(g.hired_tech_count() == 1, "1 technicien embauché")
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
	var before_obj_money := g.money
	var before_obj_rep := g.reputation
	g.ops.objective_target = 5
	g.ops.objective_progress = 5
	g._complete_objective()
	check(absf(g.money - before_obj_money - 150.0) < 0.01, "objectif : +150 €")
	check(absf(g.reputation - before_obj_rep - 2.0) < 0.01, "objectif : +2 réputation")
	check(int(g.ops.objective_target) == 5 and int(g.ops.objective_progress) == 0, "objectif : cible 5 conservée et progression remise à zéro")
	# Nettoyage d'un checkout orphelin (appareil inconnu)
	var orphan := {"id": "cust_orphan", "name": "Test", "arrived": true, "checkout_pending": true, "checkout_ready": true, "checkout_timer": 0.0, "intake_complete": true, "device_ids": [], "patience": 60.0, "max_patience": 60.0, "satisfaction": 1.0}
	g.customers.append(orphan)
	g.bench_completed["bench_2"] = {"job_id": "job_x", "customer_id": "cust_orphan", "device_id": "Inconnu", "base_time": 1.0, "remaining": 1.0, "price": 10.0, "quoted": 10.0}
	g._cleanup_loaded_jobs()
	check(g.bench_completed.get("bench_2") == null, "job terminé avec appareil inconnu nettoyé")
	check(not bool(orphan.get("checkout_pending", false)), "client en checkout orphelin libéré")
	g.customers.erase(orphan)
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
	check(g.purchase_express_supervisor() and g.express_auto, "superviseur de commandes embauché avec le Bureau")
	check(absf(before_sup - g.money - TycoonGame.EXPRESS_SUPERVISOR_COST) < 0.01, "coût du superviseur débité (5 000 €)")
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
	g.delete_save_files()
	g.free()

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
	world.room_clicked.connect(hud.open_room)
	g.world_attached = true
	await process_frame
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
	probe_char.free()
	var styles_ok := true
	var style_specs := [["manager", 3, false], ["tech", 11, false], ["tech", 22, true], ["cashier", 71, true], ["customer", 20, false], ["pedestrian", 33, true]]
	for cs in style_specs:
		var ch := CharacterVisual.new(str(cs[0]), int(cs[1]), bool(cs[2]))
		if ch.rig == null or ch.head_root == null or ch.head_root.get_child_count() < 5 or ch.arm_pivots.size() != 2 or ch.leg_pivots.size() != 2 or ch._eye_roots.size() != 2:
			styles_ok = false
		ch.free()
	check(styles_ok, "personnages complets pour chaque style (gérant, technicien H/F, caissier, client, piéton)")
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
	check(hud.room_body.get_child_count() >= 3, "panneau pièce verrouillée : contenu affiché")
	g.add_full_money()
	g.add_full_reputation()
	g.upgrade_shop()
	await process_frame
	hud.open_room("storage")
	await process_frame
	hud._on_unlock_pressed("storage")
	await process_frame
	check(g.unlocked_rooms.has("storage"), "Réserve débloquée via le panneau")
	check(world.room_nodes.has("storage") and is_instance_valid(world.room_nodes["storage"]), "pièce Réserve reconstruite dans le monde")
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
	check(b2 != null and absf(b2.position.x - 20.5) < 0.05 and absf(b2.position.z - 0.8) < 0.05, "établi 2 placé dans la Réserve (20.5, 0.8)")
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
	check(not hud.room_panel.visible and hud.left_col.visible and world._focus_room_id == "", "panneau pièce fermé : cartes réaffichées et caméra revenue à la vue d'ensemble")
	for tab in ["shop", "workbenches", "employees", "training", "tools", "contracts", "system"]:
		hud._switch_tab(tab)
		await process_frame
		var expected: int = g.get_menu_rows(tab).size()
		check(expected > 0 and hud.rows_box.get_child_count() == expected, "onglet %s : %d lignes affichées" % [tab, hud.rows_box.get_child_count()])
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
	hud._on_row_pressed("sys_night", Callable(g, "set_time_of_day").bind("night"), false, false, "Ambiance de nuit", "Nuit", "NUIT")
	hud._on_row_pressed("sys_night", Callable(g, "set_time_of_day").bind("night"), false, false, "Ambiance de nuit", "Nuit", "NUIT")
	world._process(0.1)
	check(g.time_of_day == "night" and world._applied_time == "night", "ambiance nuit appliquée au monde")
	check(world.sun.light_energy < 0.6, "soleil atténué la nuit (%.2f)" % world.sun.light_energy)
	hud._on_row_pressed("sys_fog", Callable(g, "toggle_weather").bind(TycoonGame.WEATHER_FOG), false, false, "Brouillard", "Météo", "ACTIVER")
	hud._on_row_pressed("sys_fog", Callable(g, "toggle_weather").bind(TycoonGame.WEATHER_FOG), false, false, "Brouillard", "Météo", "ACTIVER")
	world._process(0.1)
	check(world.env.fog_enabled, "brouillard activé (cumulé avec la pluie)")
	hud._set_speed(4.0)
	check(is_equal_approx(g.time_multiplier, 4.0), "vitesse ×4 appliquée")
	hud._set_speed(1.0)
	hud._on_toast("Test de notification", "info")
	await process_frame
	var found_toast := false
	for t in hud.toast_box.get_children():
		for c in t.get_children():
			if c is Label and str(c.text) == "Test de notification":
				found_toast = true
	check(found_toast, "toast affiché (cap %d)" % hud.toast_box.get_child_count())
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
	check(world.env.fog_enabled == false and not world.rain_particles.emitting, "météo réinitialisée après nouvelle partie")
	hud.queue_free()
	world.queue_free()
	g.queue_free()
	await process_frame
