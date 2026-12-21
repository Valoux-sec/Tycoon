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

func _run() -> void:
	print("=== Smoke test — Electronics Repair Tycoon (Godot) ===")
	var real_save := "user://savegame.json"
	var real_save_before := FileAccess.get_file_as_string(real_save) if FileAccess.file_exists(real_save) else ""
	# Les tests utilisent leur propre fichier : la sauvegarde réelle du joueur n'est jamais touchée.
	TycoonGame.save_path = "user://savegame_test.json"
	_clean_saves()
	_test_pure_simulation()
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
	check(int(clamped.required) == TycoonGame.EXPRESS_MAX_REQUIRED and int(clamped.progress) <= int(clamped.required) and float(clamped.reward) <= 5000.0 and float(clamped.rep) <= 10.0, "commande express chargée : besoin, progression et récompense plafonnés")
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
	# Circulation : arrêt avant le passage piéton au feu rouge, puis redémarrage au vert.
	world._traffic_light_clock = 6.7
	for i in 240:
		world._process_traffic(1.0 / 60.0)
	var stopped_ok := true
	var stopped: Array = []
	for v in world.vehicles:
		if float(v.v) < 0.1:
			stopped.append(v)
			var half_len := float(v.length) * 0.5
			if int(v.dir) > 0:
				if float(v.x) + half_len > ShopWorld.TRAFFIC_STOP_LINE_EAST_X + 0.02:
					stopped_ok = false
			else:
				if float(v.x) - half_len < ShopWorld.TRAFFIC_STOP_LINE_WEST_X - 0.02:
					stopped_ok = false
	check(stopped_ok and stopped.size() >= 2, "feux rouges : %d véhicule(s) arrêté(s) avant leur ligne" % stopped.size())
	world._traffic_light_clock = 0.0
	for i in 90:
		world._process_traffic(1.0 / 60.0)
	var restarted := 0
	for v in stopped:
		if float(v.v) > 0.5:
			restarted += 1
	check(stopped.size() >= 2 and restarted == stopped.size(), "feu vert : les véhicules arrêtés redémarrent (%d/%d)" % [restarted, stopped.size()])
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
	var storage_pos: Vector2 = g.room_def("storage").pos
	check(b2 != null and absf(b2.position.x - (storage_pos.x + 1.4)) < 0.05 and absf(b2.position.z - (storage_pos.y + 0.6)) < 0.05, "établi 2 placé dans la Réserve (local 1.4, 0.6)")
	check(b2 != null and absf(b2.position.y - 0.11) < 0.01, "établi 2 posé sur le sol de la Réserve (y = 0,11)")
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
	check(unlocked_ok, "repli : 8 coques débloquées strictement dans 14 × 8 m (jointives, sans liseré)")
	world.queue_free()
	g.queue_free()
	await process_frame
	SculptaAssetLibrary._missing = saved_missing
	SculptaAssetLibrary._scene_cache = saved_cache
