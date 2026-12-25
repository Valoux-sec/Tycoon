extends SceneTree

const TestHelpers := preload("res://tests/test_helpers.gd")
## Parcours en conditions de fin de partie et caisse des tournées automatiques.
## Exécuter avec --headless --path Godot --script res://tests/activity_test.gd.

var checks := 0
var failures := 0
var game := TycoonGame.new()

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[ÉCHEC] " + message)

func _run() -> void:
	TycoonGame.save_path = "user://tycoon_activity_test.json"
	root.add_child(game)
	game.delete_save_files()
	game.setup(427)
	game._tick_spawn(3.0)
	game._tick_spawn(15.0)
	game._tick_spawn(15.0)
	_check(game.customers.size() == 2, "Un client en attente par établi actif au démarrage")
	game.customers.pop_back()
	game._tick_spawn(0.1)
	_check(game.customers.size() == 2 and game.customer_counter == 3, "Reprise de la file dès la libération d'un créneau")
	game.start_fresh(false, false)
	_test_delivery()
	_test_sound()
	game.start_fresh(false, false)
	_build_shop()
	var world := ShopWorld.new()
	root.add_child(world)
	world.setup(game)
	world.set_process(false)
	_test_routes(world)
	_test_waiting_room(world)
	_test_hud(world)
	game.start_fresh(false, false)
	_check(world.activity.walkers.is_empty() and not is_instance_valid(world.activity.truck), "Aucun livreur ni camion après une réinitialisation")
	_check(game.delivery_level == 0 and game.delivery_elapsed == 0.0, "Remise à zéro du quai")
	game.delete_save_files()
	await process_frame
	print("=== %d vérifications, %d échec(s) ===" % [checks, failures])
	quit(1 if failures else 0)

func _test_delivery() -> void:
	var start := game.money
	_check(game._advance_deliveries(80) == 0 and game.money == start and not game.upgrade_delivery(), "Quai fermé")
	var patience := game.total_patience_bonus()
	game.unlocked_rooms["parking_part_1"] = true
	game.unlocked_rooms["parking_part_2"] = true
	_check(is_equal_approx(game.total_patience_bonus(), patience + 10.0), "Patience des deux parkings")
	game.unlocked_rooms["delivery_zone"] = true
	_check(not game.upgrade_delivery() and game.money == start, "Pas d'achat à crédit")
	_check(game._advance_deliveries(29.5) == 0 and game.money == start, "Pas d'avance de trésorerie")
	_check(game._advance_deliveries(0.5) == 1 and game.money == start + 30 and game.day_income == 30, "Premier camion")
	_check(game._advance_deliveries(63.25) == 2 and game.money == start + 90 and game.delivery_elapsed == 3.25, "Tournées multiples avec reste")
	game.money = 50000.0
	for payout in [60, 100, 160]:
		var expected := game.money - game.delivery_next_cost()
		_check(game.upgrade_delivery() and game.money == expected, "Coût du palier %d" % payout)
		_check(game._advance_deliveries(30.0) == 1 and game.money == expected + payout, "Gain de %d €" % payout)
	_check(not game.upgrade_delivery() and game.delivery_next_cost() == 0, "Dernier palier")
	var data := game._build_save_data()
	data.erase("delivery_level")
	data.erase("delivery_elapsed")
	_check(game._is_valid_save_data(data), "Compatibilité des anciennes parties")
	var legacy := TycoonGame.new()
	legacy.setup(10)
	data.unlocked_rooms = ["reception", "office"]
	data.saved_at = 0.0
	_check(legacy._apply_loaded_data(data) and legacy.unlocked_rooms.has_all(["office", "showroom", "storage"]), "Un Bureau déjà payé reste relié à l'Accueil")
	_check(legacy.money == game.money and legacy.delivery_level == 0 and legacy.delivery_elapsed == 0.0 and legacy.get_room_progress("showroom") == 0, "Raccordement sans débit ni modules gratuits")
	legacy.free()
	data.delivery_level = 4
	_check(not game._is_valid_save_data(data), "Niveau hors limites rejeté")
	data.delivery_level = 0
	data.delivery_elapsed = 30
	_check(not game._is_valid_save_data(data), "Tournée terminée rejetée")
	_check(game.save_game(), "Sauvegarde avec un quai")
	var loaded := TycoonGame.new()
	loaded.setup(17)
	_check(loaded.load_game() and loaded.delivery_level == 3 and absf(loaded.delivery_elapsed - 3.25) < 3.0, "Reprise de la tournée en cours")
	loaded.free()
	game.bench_levels.clear()
	start = game.money
	_check(game.apply_offline_progress(Time.get_unix_time_from_system() - 57.0) and game.money == start + 320.0, "Tournée partielle et deux versements hors ligne sans établi")
	start = game.money
	_check(game.apply_offline_progress(Time.get_unix_time_from_system() - 86400.0) and game.money == start + 120.0 * 160, "Plafond hors ligne de 120 camions")

func _build_shop() -> void:
	TestHelpers.add_full_money(game)
	TestHelpers.add_full_reputation(game)
	game.xp = TycoonGame.XP_FOR_MAX_LEVEL
	game.level = game.level_from_xp(game.xp)
	game.shop_level_index = game.c.shop_levels.size() - 1
	for _pass in game.c.rooms.size():
		for room in game.c.rooms:
			var id := str(room.id)
			if not game.unlocked_rooms.has(id) and game.can_unlock_room(id):
				game.unlock_room(id)
			while game.can_purchase_room_item(id):
				game.purchase_room_item(id)
	for _idx in game.c.bench_slots.size():
		if not game.purchase_workbench():
			break
	_check(game.bench_levels.size() == 12 and game.unlocked_rooms.size() == 11, "Toutes les pièces accessibles")

func _test_sound() -> void:
	const AUDIO := preload("res://scripts/shop_audio.gd")
	const PATH := "user://tycoon_activity_test_volume.cfg"
	var sound := AUDIO.new()
	root.add_child(sound)
	sound.setup(game, PATH)
	sound.set_volume(40)
	for key in sound.EFFECTS:
		var clip: AudioStream = sound.EFFECTS[key]
		_check(clip.get_length() > 0.1 and clip.get_length() < 0.5, "Effet court chargé %s" % key)
	game.repair_paid.emit("", 0, 0, 0, "", "")
	game.delivery_paid.emit(30)
	_check(sound._next_play.has("coins") and sound._next_play.has("parcel"), "Signaux de paiement reliés au son")
	sound._next_play["coins"] = Time.get_ticks_msec() + 10000
	var gate: int = sound._next_play.coins
	sound.play("coins")
	_check(sound._next_play.coins == gate, "Encaissements rapprochés sans superposition")
	sound.toggle_mute()
	sound.play("click")
	_check(sound.volume == 0 and not sound._next_play.has("click"), "Coupure immédiate du son")
	sound.toggle_mute()
	_check(sound.volume == 40, "Rétablissement du volume précédent")
	sound.free()
	var reloaded := AUDIO.new()
	root.add_child(reloaded)
	reloaded.setup(game, PATH)
	_check(reloaded.volume == 40, "Volume conservé")
	reloaded.free()
	_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH)) == OK, "Nettoyage des préférences isolées")

func _test_routes(world: ShopWorld) -> void:
	var activity = world.activity
	_check(activity.walkers.size() == 7, "Passages en atelier, annexes et extérieur")
	var visited := {}
	for key in activity.walkers:
		visited[key] = {}
	for i in 2000:
		activity.step(world, 0.05)
		for key in activity.walkers:
			var path: Dictionary = activity.walkers[key]
			if path.wait > 0.0:
				visited[key][path.index] = true
	for key in visited:
		var path: Dictionary = activity.walkers[key]
		_check(visited[key].size() == path.points.size(), "Circuit %s incomplet %s, arrêt en %s vers %s" % [key, visited[key], path.actor.position, path.points[path.index]])
	game.delivery_elapsed = 13.0
	activity.step(world, 0.05)
	_check(not activity.truck.visible and not activity.package.visible, "Retour hors champ")
	game.delivery_elapsed = 19.0
	activity.step(world, 0.05)
	var inbound: Vector3 = activity.truck.position
	_check(activity.truck.visible and inbound.z < -4.0, "Trajet vers le quai")
	game.delivery_elapsed = 28.0
	activity.step(world, 0.05)
	_check(activity.package.visible and activity.truck.position.z > 0.0, "Déchargement")
	game._advance_deliveries(2.0)
	activity.step(world, 0.05)
	_check(not activity.package.visible and activity._receipt.visible, "Départ et versement synchronisés")
	game.delivery_elapsed = 5.0
	activity.step(world, 0.05)
	_check(activity.truck.position.x > inbound.x and activity.truck.position.z < -4.0, "Retour sur la voie opposée")

func _test_waiting_room(world: ShopWorld) -> void:
	var actor := CharacterVisual.new("customer", 3, true)
	world.add_child(actor)
	var points := GameContent.queue_points()
	for seat in GameContent.seat_points():
		points.append(seat.pos)
	_check(points.size() == 18 and game.active_seats() == 12, "Capacité du salon et de la file")
	for i in points.size():
		var counter := GameContent.counter_service_point(i % 4)
		actor.position = counter
		for target in [points[i], counter]:
			var reached := false
			for _frame in 240:
				if world._customer_walk(actor, target, 0.05, 3.2):
					reached = true
					break
			_check(reached and actor.position.distance_to(target) < 0.5, "Place %d inaccessible de %s vers %s" % [i, actor.position, target])
	actor.queue_free()

func _test_hud(world: ShopWorld) -> void:
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.setup(game, world)
	hud.open_room("delivery_zone")
	_check(hud.room_buy_button != null and not hud.room_buy_button.disabled and hud._route_progress.value == game.delivery_elapsed, "Amélioration et compteur visibles")
	for i in 3:
		if hud.room_buy_button != null:
			hud.room_buy_button.pressed.emit()
			await create_timer(0.35).timeout
		_check(game.delivery_level == i + 1, "Un appui pour le palier %d" % (i + 2))
	_check(hud.room_buy_button == null, "Pas de bouton au dernier palier")
	hud.open_room("parking_part_1")
	_check(hud._route_progress == null and hud.room_buy_button == null, "Aucune action inutile sur le parking")
	hud.queue_free()
