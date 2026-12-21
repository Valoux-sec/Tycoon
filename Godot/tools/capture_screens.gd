extends SceneTree
## Outil de captures d'écran réelles du jeu (Vulkan, fenêtre 1280x720).
## Usage :
##   godot --path Godot --rendering-driver vulkan --resolution 1280x720 \
##     --script res://tools/capture_screens.gd -- <dossier_sortie>
## Les sauvegardes sont isolées par la variable d'environnement APPDATA (voir README).
## Produit : ambiances, menus (7 onglets + confirmation armée + onglets à l'état complet), galerie de
## personnages (studio), gros plans, boutique complète, les 11 panneaux de pièce, panneau verrouillé,
## notifications, Laboratoire et Salle premium, Accueil, popups cadeau du jour et bonus de retour (66 vues).
## Les attentes avant chaque capture après un changement d'heure ou de météo laissent le fondu de 0,6 s se terminer.

const GALLERY_CENTER := Vector3(14.0, 0.07, 12.0)
const ISO_RIGHT := Vector3(-0.70710678, 0.0, -0.70710678)
const ISO_BACK := Vector3(-0.70710678, 0.0, 0.70710678)

var _out_dir: String = ""
var game: TycoonGame
var hud: GameHUD
var world: ShopWorld
var _gallery_root: Node3D = null
var _stage_errors: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	else:
		_out_dir = ProjectSettings.globalize_path("user://captures")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run.call_deferred()

func _run() -> void:
	# Double isolation : fichier de sauvegarde dédié (même sans APPDATA isolé) + dossier APPDATA externe.
	TycoonGame.save_path = "user://capture_save.json"
	# Partie neuve : on nettoie uniquement la sauvegarde du dossier isolé (l'aléa de simulation reste libre).
	var cleaner := TycoonGame.new()
	cleaner.delete_save_files()
	cleaner.free()
	var scene: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	game = scene.get("game")
	hud = scene.get("hud")
	world = scene.get("world")
	if game == null or hud == null or world == null:
		printerr("Capture: Main.tscn n'a pas exposé game/hud/world.")
		quit(1)
		return
	# Laisse la boucle tourner pour peupler l'atelier (clients, gérant au comptoir).
	game.time_multiplier = 2.0
	await _wait(5.0)
	game.time_multiplier = 1.0
	await _wait(0.3)

	# ── 1. Vue isométrique, ambiances et météo ─────────────────────────────
	await _wait(0.5)
	await _shot("01_iso_jour")
	hud.root.visible = false
	await _wait(0.2)
	await _shot("02_iso_jour_sans_hud")
	hud.root.visible = true
	game.set_time_of_day("dusk")
	await _wait(0.7)
	await _shot("03_iso_crepuscule")
	game.set_time_of_day("night")
	await _wait(0.7)
	await _shot("04_iso_nuit")
	game.toggle_weather(GameContent.WEATHER_RAIN)
	await _wait(0.9)
	await _shot("05_nuit_pluie")
	game.toggle_weather(GameContent.WEATHER_RAIN)
	game.set_time_of_day("day")
	await _wait(0.5)
	game.toggle_weather(GameContent.WEATHER_FOG)
	await _wait(0.8)
	await _shot("06_jour_brouillard")
	game.toggle_weather(GameContent.WEATHER_FOG)
	game.set_time_of_day("night")
	game.toggle_weather(GameContent.WEATHER_RAIN)
	game.toggle_weather(GameContent.WEATHER_STORM)
	await _wait(0.7)
	hud.root.visible = false
	world._lightning_timer = 6.0
	world._lightning_flash = 0.22
	await process_frame
	await _shot("07_orage_nuit")
	game.toggle_weather(GameContent.WEATHER_RAIN)
	game.toggle_weather(GameContent.WEATHER_STORM)
	game.set_time_of_day("day")
	await _wait(0.6)

	# ── 2. Gros plans de jeu (sans HUD) ────────────────────────────────────
	await _focus_and_shot(Vector3(0.4, 0.9, -0.6), 0.42, "08_zoom_atelier")
	await _focus_and_shot(Vector3(3.5, 0.6, -10.6), 0.58, "09_rue_trafic")
	world.reset_camera()
	hud.root.visible = true
	await _wait(0.9)

	# ── 3. Panneau de pièce et menus ───────────────────────────────────────
	hud.open_room("main_workshop")
	await _wait(0.9)
	await _shot("10_panneau_atelier")
	hud._close_room_panel()
	await _wait(0.6)
	world.reset_camera()
	await _wait(0.6)
	# Panneau d'une pièce encore verrouillée : prérequis et bouton Débloquer.
	hud.open_room("storage")
	await _wait(0.9)
	await _shot("53_panneau_verrouille")
	hud._close_room_panel()
	await _wait(0.5)
	hud._set_menu_open(true)
	var menu_tabs := [
		["shop", "11_menu_boutique"],
		["workbenches", "12_menu_etablis"],
		["employees", "13_menu_employes"],
		["training", "14_menu_formation"],
		["contracts", "15_menu_contrats"],
		["system", "16_menu_systeme"],
	]
	for mt in menu_tabs:
		hud._switch_tab(str(mt[0]))
		await _wait(0.3)
		await _shot(str(mt[1]))
	# 7e onglet (OUTILS) et état armé : bordure dorée, bouton CONFIRMER, barre de confirmation.
	hud._switch_tab("tools")
	await _wait(0.3)
	await _shot("42_menu_outils")
	# Milieu de l'onglet OUTILS : machines.
	hud.menu_scroll.scroll_vertical = 600
	await _wait(0.3)
	await _shot("62_menu_outils_machines")
	# Bas de l'onglet OUTILS : recherche.
	hud.menu_scroll.scroll_vertical = 99999
	await _wait(0.3)
	await _shot("52_menu_outils_bas")
	hud._switch_tab("system")
	await _wait(0.3)
	hud._on_row_pressed("sys_rain", Callable(game, "toggle_weather").bind(GameContent.WEATHER_RAIN), false, false, "Pluie", "Météo", "ACTIVER")
	await _wait(0.3)
	await _shot("43_menu_confirmation_armee")
	hud._cancel_armed()
	await _wait(0.2)
	hud._set_menu_open(false)
	await _wait(0.4)

	# ── 4. Galerie de personnages (studio sur pelouse, HUD masqué) ─────────
	_enter_gallery_mode()
	var equipe := [
		{"style": "manager", "seed": 3, "female": false, "lane": -2.3, "row": 0.0},
		{"style": "tech", "seed": 11, "female": false, "lane": -1.15, "row": 0.0},
		{"style": "tech", "seed": 22, "female": true, "lane": 0.0, "row": 0.0},
		{"style": "cashier", "seed": 71, "female": true, "lane": 1.15, "row": 0.0},
		{"style": "cashier", "seed": 74, "female": false, "lane": 2.3, "row": 0.0},
	]
	await _gallery_shot(equipe, 0.19, 1.0, "17_equipe_chantier")
	var clients := [
		{"style": "customer", "seed": 4, "female": false, "lane": -4.5, "row": 0.0},
		{"style": "customer", "seed": 6, "female": true, "lane": -3.5, "row": 0.0},
		{"style": "customer", "seed": 12, "female": false, "lane": -2.5, "row": 0.0},
		{"style": "customer", "seed": 9, "female": true, "lane": -1.5, "row": 0.0},
		{"style": "customer", "seed": 17, "female": false, "lane": -0.5, "row": 0.0},
		{"style": "customer", "seed": 14, "female": true, "lane": 0.5, "row": 0.0},
		{"style": "customer", "seed": 20, "female": false, "lane": 1.5, "row": 0.0},
		{"style": "customer", "seed": 22, "female": true, "lane": 2.5, "row": 0.0},
		{"style": "customer", "seed": 23, "female": false, "lane": 3.5, "row": 0.0},
		{"style": "customer", "seed": 31, "female": true, "lane": 4.5, "row": 0.0},
	]
	await _gallery_shot(clients, 0.28, 1.0, "18_clients")
	var pietons := [
		{"style": "pedestrian", "seed": 33, "female": true, "lane": -2.2, "row": 0.0},
		{"style": "pedestrian", "seed": 37, "female": false, "lane": -1.1, "row": 0.0},
		{"style": "pedestrian", "seed": 40, "female": true, "lane": 0.0, "row": 0.0},
		{"style": "pedestrian", "seed": 44, "female": false, "lane": 1.1, "row": 0.0},
		{"style": "pedestrian", "seed": 49, "female": true, "lane": 2.2, "row": 0.0},
	]
	await _gallery_shot(pietons, 0.2, 1.0, "19_pietons")
	var tous: Array = []
	for e in equipe:
		var copy_e: Dictionary = e.duplicate()
		copy_e["row"] = 0.0
		tous.append(copy_e)
	for c in clients:
		var copy_c: Dictionary = c.duplicate()
		copy_c["lane"] = float(c["lane"]) * 0.80
		copy_c["row"] = 1.95
		tous.append(copy_c)
	for p in pietons:
		var copy_p: Dictionary = p.duplicate()
		copy_p["lane"] = float(p["lane"]) * 0.90
		copy_p["row"] = 3.6
		tous.append(copy_p)
	await _gallery_shot(tous, 0.42, 1.15, "20_tous_personnages")
	await _gallery_shot([{"style": "manager", "seed": 3, "female": false, "lane": 0.0, "row": 0.0}], 0.11, 1.02, "21_gros_plan_gerant")
	await _gallery_shot([{"style": "tech", "seed": 11, "female": false, "lane": 0.0, "row": 0.0}], 0.11, 1.02, "22_gros_plan_technicien")
	await _gallery_shot([{"style": "cashier", "seed": 71, "female": true, "lane": 0.0, "row": 0.0}], 0.11, 1.02, "23_gros_plan_caissier")
	await _gallery_shot([{"style": "customer", "seed": 20, "female": false, "lane": 0.0, "row": 0.0}], 0.11, 1.02, "24_gros_plan_client")
	await _gallery_shot([{"style": "customer", "seed": 31, "female": true, "lane": 0.0, "row": 0.0}], 0.11, 1.02, "25_gros_plan_cliente")
	_exit_gallery_mode()

	# ── 5. Boutique complète : pièces, personnel, mobilier ─────────────────
	_stage_full_shop()
	if not _stage_errors.is_empty():
		printerr("Capture: préparation incomplète : ", ", ".join(_stage_errors))
		quit(1)
		return
	await _wait(0.3)
	game.time_multiplier = 4.0
	await _wait(9.0)
	game.time_multiplier = 1.0
	await _wait(0.4)
	await _inject_customers(8)
	await _wait(1.2)
	hud.root.visible = true
	await _focus_and_shot(Vector3(0.0, 0.5, 9.0), 1.20, "26_boutique_complete_jour")
	hud.root.visible = false
	await _focus_and_shot(Vector3(-0.9, 0.5, 5.8), 1.68, "27_grande_vue_complexe")
	await _focus_and_shot(Vector3(14.0, 0.8, -1.8), 0.50, "66_accueil_ensemble")
	await _focus_and_shot(Vector3(0.4, 0.9, -0.6), 0.42, "28_equipe_atelier")
	await _focus_and_shot(Vector3(3.4, 1.0, 0.4), 0.17, "29_zoom_technicien")
	await _inject_customers(10)
	await _wait(1.2)
	await _focus_and_shot(Vector3(-0.2, 0.78, -2.5), 0.23, "30_zoom_caisse")
	await _focus_and_shot(Vector3(-4.7, 0.9, -0.2), 0.25, "31_clients_attente")
	world.reset_camera()
	hud.root.visible = true
	await _wait(0.9)
	hud.open_room("storage")
	await _wait(0.9)
	await _shot("32_panneau_reserve")
	hud._close_room_panel()
	await _wait(0.5)
	hud.root.visible = false
	# ── 6. Laboratoire et Salle premium : établis repositionnés ────────────
	await _focus_and_shot(Vector3(-21.0, 0.5, 4.0), 0.95, "33_parking_livraison")
	await _focus_and_shot(Vector3(17.3, 0.9, 9.9), 0.30, "34_laboratoire_etablis")
	await _focus_and_shot(Vector3(17.3, 0.85, 9.4), 0.16, "61_laboratoire_zoom_etabli")
	await _focus_and_shot(Vector3(14.4, 0.8, 7.6), 0.48, "35_laboratoire_ensemble")
	await _focus_and_shot(Vector3(16.6, 0.85, 16.9), 0.30, "36_salle_premium_etablis")
	await _focus_and_shot(Vector3(14.2, 0.8, 16.0), 0.46, "37_salle_premium_ensemble")
	world.reset_camera()
	hud.root.visible = true
	await _wait(0.9)
	hud.open_room("laboratory")
	await _wait(1.0)
	await _shot("38_panneau_laboratoire")
	hud._close_room_panel()
	await _wait(0.5)
	hud.open_room("premium_lab")
	await _wait(1.0)
	await _shot("39_panneau_salle_premium")
	hud._close_room_panel()
	await _wait(0.5)
	# Les 7 autres panneaux de pièce (avec 10, 32, 38 et 39, les 11 pièces sont couvertes).
	var room_panels := [
		["reception", "44_panneau_accueil"],
		["office", "45_panneau_bureau"],
		["break_room", "46_panneau_salle_pause"],
		["showroom", "47_panneau_exposition"],
		["parking_part_1", "48_panneau_parking_1"],
		["parking_part_2", "49_panneau_parking_2"],
		["delivery_zone", "50_panneau_zone_livraison"],
	]
	for rp in room_panels:
		hud.open_room(str(rp[0]))
		await _wait(0.9)
		await _shot(str(rp[1]))
		hud._close_room_panel()
		await _wait(0.5)
	# Menus à l'état complet : boutique aménagée, équipe, contrats et caisse.
	hud.root.visible = true
	hud._set_menu_open(true)
	await _wait(0.4)
	var full_tabs := [
		["shop", "54_menu_boutique_complete"],
		["workbenches", "55_menu_etablis_complet"],
		["employees", "56_menu_employes_equipe"],
	]
	for ft in full_tabs:
		hud._switch_tab(str(ft[0]))
		await _wait(0.3)
		await _shot(str(ft[1]))
	# Bas de l'onglet EMPLOYÉS : réception, caissiers et embauche.
	hud.menu_scroll.scroll_vertical = 99999
	await _wait(0.3)
	await _shot("57_menu_employes_caisse")
	var full_tabs2 := [
		["training", "58_menu_formation_complete"],
		["contracts", "59_menu_contrats_actifs"],
	]
	for ft in full_tabs2:
		hud._switch_tab(str(ft[0]))
		await _wait(0.3)
		await _shot(str(ft[1]))
	# Bas de l'onglet SYSTÈME : outils de test et nouvelle partie.
	hud._switch_tab("system")
	await _wait(0.3)
	hud.menu_scroll.scroll_vertical = 99999
	await _wait(0.3)
	await _shot("60_menu_systeme_bas")
	hud._set_menu_open(false)
	await _wait(0.4)
	# Notifications (toasts) visibles, sans les effacer avant la prise.
	hud.root.visible = true
	hud._on_toast("Objectif atteint : +150 € · +2 rép.", "reward")
	hud._on_toast("Commande express livrée : +204 € · +1,4 rép.", "success")
	hud._on_toast("Julie a perdu patience et quitté l'atelier (-21,5 rép.).", "warning")
	await _wait(0.3)
	await _shot("51_notifications", false)
	_clear_toasts()
	world.focus_camera_on(Vector3(2.0, 0.5, 8.0), 1.12)
	game.set_time_of_day("dusk")
	await _wait(1.0)
	await _shot("40_boutique_complete_crepuscule")
	game.set_time_of_day("night")
	game.toggle_weather(GameContent.WEATHER_RAIN)
	await _wait(1.1)
	await _shot("41_boutique_complete_nuit_pluie")
	game.toggle_weather(GameContent.WEATHER_RAIN)
	game.set_time_of_day("day")
	# ── 6. Popups tycoon : cadeau du jour et bonus de retour ──────────────
	hud.root.visible = true
	hud._open_daily_popup()
	await _wait(0.5)
	await _shot("63_popup_cadeau_jour")
	hud._on_daily_claim_pressed()
	await _wait(0.5)
	await _shot("65_popup_cadeau_recupere")
	hud._close_daily_popup()
	await _wait(0.3)
	game.last_offline_summary = {"repairs": 12, "clients": 12, "money": 540.0, "reputation": 1.16, "contracts": 1, "xp": 67, "elapsed": 1800.0, "staffed_benches": 1, "extra_money": 120.0, "extra_rep": 0.2, "extra_xp": 19}
	hud._open_offline_popup()
	await _wait(0.5)
	await _shot("64_popup_bon_retour")
	hud._on_offline_claim_pressed()
	await _wait(0.3)
	if not _stage_errors.is_empty():
		printerr("Capture: échec(s) : ", ", ".join(_stage_errors))
		quit(1)
		return
	print("Captures écrites dans : ", _out_dir)
	quit(0)

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _focus_and_shot(point: Vector3, zoom_level: float, shot_name: String) -> void:
	world.focus_camera_on(point, zoom_level)
	await _wait(0.9)
	await _shot(shot_name)

func _clear_toasts() -> void:
	if hud == null or hud.toast_box == null:
		return
	for t in hud.toast_box.get_children():
		t.queue_free()

func _inject_customers(count: int) -> void:
	for i in count:
		if not game.try_spawn_customer(true):
			break
	for cust in game.customers:
		cust["arrival_timer"] = 0.0
		cust["arrived"] = true
	world._sync_all_customers(true)

func _shot(shot_name: String, clear_notifications: bool = true) -> void:
	if clear_notifications:
		_clear_toasts()
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img == null:
		printerr("Capture impossible : ", shot_name)
		_stage_errors.append("capture " + shot_name)
		return
	var path := _out_dir.path_join(shot_name + ".png")
	var err := img.save_png(path)
	if err != OK:
		printerr("Échec d'écriture ", path, " (code ", err, ")")
		_stage_errors.append("écriture " + shot_name)
	else:
		print("  capture ", shot_name, " ", img.get_width(), "x", img.get_height())

# ───────────────────────────── Galerie personnages ─────────────────────────────

func _enter_gallery_mode() -> void:
	hud.root.visible = false
	world.rooms_root.visible = false
	world.props_root.visible = false
	world.benches_root.visible = false
	world.characters_root.visible = false
	world.customers_root.visible = false
	world.traffic_root.visible = false
	world.pedestrians_root.visible = false

func _exit_gallery_mode() -> void:
	if _gallery_root != null and is_instance_valid(_gallery_root):
		_gallery_root.queue_free()
	_gallery_root = null
	world.rooms_root.visible = true
	world.props_root.visible = true
	world.benches_root.visible = true
	world.characters_root.visible = true
	world.customers_root.visible = true
	world.traffic_root.visible = true
	world.pedestrians_root.visible = true
	hud.root.visible = true

func _build_gallery_stage() -> void:
	if _gallery_root != null and is_instance_valid(_gallery_root):
		_gallery_root.queue_free()
	_gallery_root = Node3D.new()
	_gallery_root.name = "CaptureGallery"
	world.add_child(_gallery_root)
	# Estrade bleu nuit à liserés cyan et orange, sur la pelouse à l'est des pièces.
	PropFactory.box(_gallery_root, Vector3(14.0, 0.12, 9.0), Vector3(14.0, -0.02, 12.0), Color(0.05, 0.09, 0.16))
	PropFactory.box(_gallery_root, Vector3(13.5, 0.04, 8.5), Vector3(14.0, 0.045, 12.0), Color(0.11, 0.18, 0.29))
	PropFactory.box(_gallery_root, Vector3(13.5, 0.03, 0.11), Vector3(14.0, 0.068, 7.78), Color(0.98, 0.58, 0.16))
	PropFactory.box(_gallery_root, Vector3(13.5, 0.03, 0.11), Vector3(14.0, 0.068, 16.22), Color(0.20, 0.69, 0.90))
	PropFactory.box(_gallery_root, Vector3(0.11, 0.03, 8.4), Vector3(7.28, 0.068, 12.0), Color(0.98, 0.58, 0.16))
	PropFactory.box(_gallery_root, Vector3(0.11, 0.03, 8.4), Vector3(20.72, 0.068, 12.0), Color(0.20, 0.69, 0.90))
	var light := OmniLight3D.new()
	light.position = Vector3(13.0, 5.5, 10.5)
	light.light_color = Color(1.0, 0.93, 0.82)
	light.light_energy = 0.65
	light.omni_range = 16.0
	light.shadow_enabled = false
	_gallery_root.add_child(light)

func _gallery_shot(specs: Array, zoom_level: float, focus_y: float, shot_name: String) -> void:
	_build_gallery_stage()
	var min_lane := 999.0
	var max_lane := -999.0
	var min_row := 999.0
	var max_row := -999.0
	for s in specs:
		var lane := float(s["lane"])
		var row := float(s["row"])
		min_lane = minf(min_lane, lane)
		max_lane = maxf(max_lane, lane)
		min_row = minf(min_row, row)
		max_row = maxf(max_row, row)
		var ch := CharacterVisual.new(str(s["style"]), int(s["seed"]), bool(s["female"]))
		ch.position = GALLERY_CENTER + ISO_RIGHT * lane + ISO_BACK * row
		ch.rotation_degrees.y = -45.0
		_gallery_root.add_child(ch)
		for k in 4:
			ch.animate(0.12, false, false, false)
	var mid_lane := (min_lane + max_lane) * 0.5
	var mid_row := (min_row + max_row) * 0.5
	var center := GALLERY_CENTER + ISO_RIGHT * mid_lane + ISO_BACK * mid_row
	world.focus_camera_on(Vector3(center.x, focus_y, center.z), zoom_level)
	await _wait(0.95)
	await _shot(shot_name)

# ───────────────────────────── Boutique complète ─────────────────────────────

func _must(ok: bool, what: String) -> void:
	if not ok:
		_stage_errors.append(what)

func _stage_full_shop() -> void:
	_stage_errors.clear()
	game.add_full_money()
	game.add_full_reputation()
	for i in 10:
		if not game.upgrade_shop():
			break
	if game.shop_level_index < game.c.shop_levels.size() - 1:
		_stage_errors.append("shop max")
	for tid in ["training_android", "training_apple", "training_console", "training_pc", "training_soldering", "training_diagnostic", "training_tv", "training_drone", "training_watch"]:
		_must(game.complete_training(tid), "training " + tid)
	# Ordre de déblocage imposé par les prérequis de progression des pièces (comme Unity).
	_must(game.unlock_room("parking_part_1"), "unlock parking_part_1")
	_must(game.unlock_room("delivery_zone"), "unlock delivery_zone")
	_must(game.unlock_room("storage"), "unlock storage")
	for i in 2:
		game.purchase_room_item("storage")
	_must(game.unlock_room("reception"), "unlock reception")
	_must(game.unlock_room("parking_part_2"), "unlock parking_part_2")
	for i in 2:
		game.purchase_room_item("storage")
	_must(game.unlock_room("laboratory"), "unlock laboratory")
	for i in 3:
		game.purchase_room_item("reception")
	_must(game.unlock_room("office"), "unlock office")
	for i in 3:
		game.purchase_room_item("laboratory")
	_must(game.unlock_room("premium_lab"), "unlock premium_lab")
	for i in 3:
		game.purchase_room_item("premium_lab")
	_must(game.unlock_room("break_room"), "unlock break_room")
	for i in 3:
		game.purchase_room_item("office")
	_must(game.unlock_room("showroom"), "unlock showroom")
	# Achète tout le reste des aménagements de chaque pièce intérieure.
	for rid in ["main_workshop", "storage", "reception", "laboratory", "office", "premium_lab", "break_room", "showroom"]:
		var guard := 0
		while game.purchase_room_item(rid) and guard < 12:
			guard += 1
	_must(game.upgrade_cash_desk(), "cash desk 1")
	_must(game.upgrade_cash_desk(), "cash desk 2")
	var bench_guard := 0
	while game.purchase_workbench() and bench_guard < 20:
		bench_guard += 1
	for bid in game.bench_levels.keys():
		for k in 2:
			game.upgrade_workbench(str(bid))
	var techs_hired := 0
	for i in 12:
		if game.hire_technician("tech_intern"):
			techs_hired += 1
	if techs_hired < 12 or game.bench_levels.size() < 12:
		_stage_errors.append("boutique incomplète (%d techniciens, %d établis)" % [techs_hired, game.bench_levels.size()])
	for i in 3:
		_must(game.hire_cashier("cashier_starter"), "cashier %d" % (i + 1))
	for cid in ["contract_tablets", "contract_gamers", "contract_tvs"]:
		_must(game.start_contract(cid), "contract " + cid)
