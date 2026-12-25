extends SceneTree
## Outil de captures d'écran réelles du jeu en portrait 720×1280 (Vulkan, Forward+).
## Aucun script temporaire n'est nécessaire : la scène Main.tscn complète tourne dans un
## SubViewport 720×1280 et chaque vue est lue directement depuis ce rendu.
## Usage (depuis la racine du dépôt) :
##   GODOT="M:/Projets/Tycoon/Godot/.godot/godot-tools/Godot_v4.8-stable_win64_console.exe"
##   "$GODOT" --path Godot --rendering-driver vulkan \
##     --script res://tools/capture_screens.gd -- "<dossier_sortie>"
## Les sauvegardes sont isolées : fichier dédié user://capture_save.json, supprimé au début
## et à la fin (la vraie sauvegarde user://savegame.json n'est jamais touchée). APPDATA peut
## aussi être redirigé pour un isolement complet.
## Produit 74 vues : ambiances et météo (brouillard jour, crépuscule et nuit), gros plans,
## paliers d'établi (Basique, Pro, Expert), panneaux de pièce (dont verrouillé et module
## sélectionné), HUD portrait (5 onglets : BOUTIQUE, ÉTABLIS, ÉQUIPEMENTS, CONTRATS,
## SYSTÈME) et personnel embauché dans la fiche pièce (Accueil), aide/vitesse,
## paramètres (normal et confirmation de réinitialisation),
## page de niveau du rond d'expérience,
## confirmations armées (météo et licenciement), galerie
## studio des personnages, boutique complète aménagée, Laboratoire et Salle premium,
## notifications, popups cadeau du jour et bonus de retour.
## Les attentes après un changement d'heure ou de météo laissent le fondu de 0,6 s finir;
## la météo est un état exclusif (clair, pluie, brouillard, orage).
## Le dossier de sortie doit être un chemin Windows (C:/...) sous Windows.

const CAPTURE_WIDTH := 720
const CAPTURE_HEIGHT := 1280
const EXPECTED_SHOTS := 74
const GALLERY_CENTER := Vector3(14.0, 0.07, 12.0)
const ISO_RIGHT := Vector3(-0.70710678, 0.0, -0.70710678)
const ISO_BACK := Vector3(-0.70710678, 0.0, 0.70710678)

var _out_dir: String = ""
var _capture_viewport: SubViewport
var _scene: Node
var game: TycoonGame
var hud: GameHUD
var world: ShopWorld
var _gallery_root: Node3D = null
var _stage_errors: Array = []
var _staging_dir: String = ""
var _written_shots: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = ProjectSettings.globalize_path(args[0])
	else:
		_out_dir = ProjectSettings.globalize_path("user://captures")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run.call_deferred()

func _run() -> void:
	# Double isolation : sauvegarde dédiée (même sans APPDATA isolé) + nettoyage des captures.
	TycoonGame.save_path = "user://capture_save.json"
	var cleaner := TycoonGame.new()
	cleaner.delete_save_files()
	cleaner.free()
	_prepare_staging()
	# Rendu portrait fixe 720×1280 indépendant de la taille de la fenêtre sur le bureau.
	_capture_viewport = SubViewport.new()
	_capture_viewport.name = "CaptureViewport"
	_capture_viewport.size = Vector2i(CAPTURE_WIDTH, CAPTURE_HEIGHT)
	_capture_viewport.own_world_3d = true
	_capture_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_capture_viewport.msaa_3d = root.msaa_3d
	_capture_viewport.screen_space_aa = root.screen_space_aa
	_capture_viewport.use_debanding = root.use_debanding
	_capture_viewport.handle_input_locally = false
	root.add_child(_capture_viewport)
	_scene = load("res://scenes/Main.tscn").instantiate()
	_capture_viewport.add_child(_scene)
	await process_frame
	await process_frame
	game = _scene.get("game")
	hud = _scene.get("hud")
	world = _scene.get("world")
	if game == null or hud == null or world == null:
		printerr("Capture: Main.tscn n'a pas exposé game/hud/world.")
		await _finish(1)
		return
	# Laisse la boucle tourner pour peupler l'atelier (clients, gérant au comptoir).
	game.time_multiplier = 2.0
	await _wait(5.0)
	game.time_multiplier = 1.0
	await _wait(0.3)
	# Masque la main de tutoriel pour des captures de référence sans surimpression.
	hud.hide_tutorial_pointer()
	await _wait(0.2)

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
	game.set_weather(GameContent.WEATHER_RAIN)
	await _wait(0.9)
	await _shot("05_nuit_pluie")
	game.set_weather(GameContent.WEATHER_FOG)
	game.set_time_of_day("day")
	await _wait(0.8)
	await _shot("06_jour_brouillard")
	game.set_weather(GameContent.WEATHER_STORM)
	game.set_time_of_day("night")
	await _wait(0.7)
	hud.root.visible = false
	world.weather.trigger_lightning(1.0)
	await _shot("07_orage_nuit")
	# Brouillard au crépuscule et de nuit : même vue isométrique que 06, HUD visible.
	hud.root.visible = true
	game.set_weather(GameContent.WEATHER_FOG)
	game.set_time_of_day("dusk")
	await _wait(0.9)
	await _shot("67_brouillard_crepuscule")
	game.set_time_of_day("night")
	await _wait(0.9)
	await _shot("68_brouillard_nuit")
	game.set_weather(GameContent.WEATHER_CLEAR)
	game.set_time_of_day("day")
	# Retire le HUD réaffiché pour les deux vues de brouillard avant les gros plans sans HUD.
	hud.root.visible = false
	await _wait(0.6)

	# ── 2. Gros plans de jeu (sans HUD) ────────────────────────────────────
	await _focus_and_shot(Vector3(0.4, 0.9, -0.6), 0.72, "08_zoom_atelier")
	await _capture_bench_tiers()
	await _focus_and_shot(Vector3(3.5, 0.6, -10.6), 0.85, "09_rue_trafic")
	world.reset_camera()
	hud.root.visible = true
	await _wait(0.9)

	# ── 3. Panneau de pièce et menus (5 onglets du HUD portrait) ───────────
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
		["tools", "14_menu_equipements"],
		["contracts", "15_menu_contrats"],
		["system", "16_menu_systeme"],
	]
	for mt in menu_tabs:
		hud._switch_tab(str(mt[0]))
		await _wait(0.3)
		await _shot(str(mt[1]))
	# État armé dans SYSTÈME : bordure dorée, bouton CONFIRMER, barre de confirmation.
	hud._switch_tab("system")
	await _wait(0.3)
	if not _arm_row("system", "sys_rain"):
		_stage_errors.append("ligne système sys_rain introuvable")
	await _wait(0.3)
	await _shot("43_menu_confirmation_armee")
	hud._cancel_armed()
	await _wait(0.2)
	hud._set_menu_open(false)
	await _wait(0.4)
	# Personnel de l'Accueil : embauche et gestion dans la fiche de la pièce, dans la vue équipe.
	hud.open_room("reception", true)
	await _wait(0.9)
	hud.room_scroll.scroll_vertical = 99999
	await _wait(0.4)
	await _shot("13_panneau_accueil_personnel")
	hud._close_room_panel()
	await _wait(0.5)
	# L'Accueil est la seule pièce déjà construite au départ.
	hud.open_room("reception")
	await _wait(0.9)
	hud._on_room_tab_selected("reception_seats")
	await _wait(0.4)
	await _shot("42_panneau_module_selectionne")
	hud._close_room_panel()
	await _wait(0.5)
	hud._open_help_popup()
	await _wait(0.3)
	await _shot("52_aide_vitesse")
	hud._toggle_help_popup()
	await _wait(0.3)
	hud._open_settings_panel()
	await _wait(0.3)
	await _shot("72_parametres")
	hud.settings_reset_button.pressed.emit()
	await _wait(0.3)
	await _shot("73_parametres_confirmation")
	hud._cancel_settings_armed()
	hud._close_settings_panel()
	await _wait(0.3)
	# Page de niveau du rond d'expérience : état représentatif en cours de niveau
	# (240 XP = niveau 3, 40 / 100 XP) puis restauration exacte de la progression.
	var saved_level := game.level
	var saved_xp := game.xp
	game.xp = TycoonGame.XP_PER_LEVEL * 2 + 40
	game.level = game.level_from_xp(game.xp)
	hud._refresh_top_bar()
	hud._open_level_page()
	await _wait(0.3)
	await _shot("74_page_niveau")
	hud._close_level_page()
	game.level = saved_level
	game.xp = saved_xp
	hud._refresh_top_bar()
	await _wait(0.3)
	world.reset_camera()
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
	await _gallery_shot(equipe, 0.32, 1.0, "17_equipe_chantier")
	# Dix clients sur deux rangées pour remplir le cadre portrait.
	var clients := [
		{"style": "customer", "seed": 4, "female": false, "lane": -2.3, "row": 0.0},
		{"style": "customer", "seed": 6, "female": true, "lane": -1.15, "row": 0.0},
		{"style": "customer", "seed": 12, "female": false, "lane": 0.0, "row": 0.0},
		{"style": "customer", "seed": 9, "female": true, "lane": 1.15, "row": 0.0},
		{"style": "customer", "seed": 17, "female": false, "lane": 2.3, "row": 0.0},
		{"style": "customer", "seed": 14, "female": true, "lane": -2.3, "row": 1.9},
		{"style": "customer", "seed": 20, "female": false, "lane": -1.15, "row": 1.9},
		{"style": "customer", "seed": 22, "female": true, "lane": 0.0, "row": 1.9},
		{"style": "customer", "seed": 23, "female": false, "lane": 1.15, "row": 1.9},
		{"style": "customer", "seed": 31, "female": true, "lane": 2.3, "row": 1.9},
	]
	await _gallery_shot(clients, 0.35, 1.0, "18_clients")
	var pietons := [
		{"style": "pedestrian", "seed": 33, "female": true, "lane": -2.2, "row": 0.0},
		{"style": "pedestrian", "seed": 37, "female": false, "lane": -1.1, "row": 0.0},
		{"style": "pedestrian", "seed": 40, "female": true, "lane": 0.0, "row": 0.0},
		{"style": "pedestrian", "seed": 44, "female": false, "lane": 1.1, "row": 0.0},
		{"style": "pedestrian", "seed": 49, "female": true, "lane": 2.2, "row": 0.0},
	]
	await _gallery_shot(pietons, 0.30, 1.0, "19_pietons")
	var tous: Array = []
	for e in equipe:
		var copy_e: Dictionary = e.duplicate()
		copy_e["row"] = 0.0
		tous.append(copy_e)
	# Mêmes apparences clients que la vue 18, réparties sur une seule rangée large.
	var flat_lanes := [-4.5, -3.5, -2.5, -1.5, -0.5, 0.5, 1.5, 2.5, 3.5, 4.5]
	for i in clients.size():
		var copy_c: Dictionary = (clients[i] as Dictionary).duplicate()
		copy_c["lane"] = float(flat_lanes[i]) * 0.80
		copy_c["row"] = 2.0
		tous.append(copy_c)
	for p in pietons:
		var copy_p: Dictionary = p.duplicate()
		copy_p["lane"] = float(p["lane"]) * 0.90
		copy_p["row"] = 4.0
		tous.append(copy_p)
	await _gallery_shot(tous, 0.48, 1.15, "20_tous_personnages")
	await _gallery_shot([{"style": "manager", "seed": 3, "female": false, "lane": 0.0, "row": 0.0}], 0.075, 1.0, "21_gros_plan_gerant")
	await _gallery_shot([{"style": "tech", "seed": 11, "female": false, "lane": 0.0, "row": 0.0}], 0.075, 1.0, "22_gros_plan_technicien")
	await _gallery_shot([{"style": "cashier", "seed": 71, "female": true, "lane": 0.0, "row": 0.0}], 0.075, 1.0, "23_gros_plan_caissier")
	await _gallery_shot([{"style": "customer", "seed": 20, "female": false, "lane": 0.0, "row": 0.0}], 0.075, 1.0, "24_gros_plan_client")
	await _gallery_shot([{"style": "customer", "seed": 31, "female": true, "lane": 0.0, "row": 0.0}], 0.075, 1.0, "25_gros_plan_cliente")
	_exit_gallery_mode()

	# ── 5. Boutique complète : pièces, personnel, mobilier ─────────────────
	_stage_full_shop()
	if not _stage_errors.is_empty():
		printerr("Capture: préparation incomplète : ", ", ".join(_stage_errors))
		await _finish(1)
		return
	await _wait(0.3)
	game.time_multiplier = 4.0
	await _wait(9.0)
	game.time_multiplier = 1.0
	await _wait(0.4)
	await _inject_customers(8)
	await _wait(1.2)
	hud.root.visible = true
	await _focus_and_shot(Vector3(6.5, 0.5, 10.0), 1.55, "26_boutique_complete_jour")
	hud.root.visible = false
	await _focus_and_shot(Vector3(-0.9, 0.5, 5.8), 1.75, "27_grande_vue_complexe")
	await _focus_and_shot(Vector3(0.0, 0.8, 0.0), 0.92, "66_accueil_ensemble")
	await _focus_and_shot(Vector3(14.0, 0.9, 0.0), 0.88, "28_equipe_atelier")
	var bench_pos := game.slot_world_pos("bench_1")
	await _focus_and_shot(Vector3(bench_pos.x, 1.0, bench_pos.y - 0.4), 0.30, "29_zoom_technicien")
	await _inject_customers(10)
	await _wait(1.2)
	await _focus_and_shot(Vector3(-0.2, 0.78, -2.5), 0.38, "30_zoom_caisse")
	await _focus_and_shot(Vector3(4.6, 0.9, -7.2), 0.57, "31_clients_attente")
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
	await _focus_and_shot(Vector3(-21.0, 0.5, 4.0), 1.35, "33_parking_livraison")
	await _focus_and_shot(Vector3(17.3, 0.9, 9.9), 0.57, "34_laboratoire_etablis")
	await _focus_and_shot(Vector3(17.3, 0.85, 9.4), 0.30, "61_laboratoire_zoom_etabli")
	await _focus_and_shot(Vector3(14.4, 0.8, 7.6), 0.92, "35_laboratoire_ensemble")
	await _focus_and_shot(Vector3(16.6, 0.85, 16.9), 0.57, "36_salle_premium_etablis")
	await _focus_and_shot(Vector3(14.2, 0.8, 16.0), 0.88, "37_salle_premium_ensemble")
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
		if rp[0] == "delivery_zone":
			game.delivery_elapsed = 27.1
		hud.open_room(str(rp[0]))
		await _wait(0.9)
		await _shot(str(rp[1]))
		hud._close_room_panel()
		await _wait(0.5)
	# Menus à l'état complet : boutique aménagée, équipe, équipements et contrats.
	hud.root.visible = true
	hud._set_menu_open(true)
	await _wait(0.4)
	var full_tabs := [
		["shop", "54_menu_boutique_complete"],
		["workbenches", "55_menu_etablis_complet"],
	]
	for ft in full_tabs:
		hud._switch_tab(str(ft[0]))
		await _wait(0.3)
		await _shot(str(ft[1]))
	# ÉQUIPEMENTS à l'état complet : formations validées puis outils possédés.
	hud._switch_tab("tools")
	await _wait(0.3)
	await _shot("58_menu_equipements_complete")
	# Fiche de l'Accueil à l'état complet, puis statistiques.
	hud._set_menu_open(false)
	hud._open_stats_panel()
	await _wait(0.3)
	await _shot("57_statistiques")
	hud._close_stats_panel()
	await _wait(0.4)
	hud.open_room("reception", true)
	await _wait(0.9)
	hud.room_scroll.scroll_vertical = 99999
	await _wait(0.4)
	await _shot("56_panneau_accueil_personnel_complet")
	# Carte employé armée pour un licenciement (confirmation rouge en deux temps).
	if not _arm_employee_secondary("reception"):
		_stage_errors.append("carte employé secondaire introuvable")
	await _wait(0.3)
	await _shot("62_panneau_accueil_licenciement_arme")
	hud._cancel_armed()
	await _wait(0.2)
	hud._close_room_panel()
	await _wait(0.4)
	hud._set_menu_open(true)
	await _wait(0.4)
	hud._switch_tab("contracts")
	await _wait(0.3)
	await _shot("59_menu_contrats_actifs")
	# Bas de l'onglet SYSTÈME : sauvegarde et nouvelle partie.
	hud._switch_tab("system")
	await _wait(0.3)
	hud.menu_scroll.scroll_vertical = 99999
	await _wait(0.3)
	await _shot("60_menu_systeme_bas")
	hud._set_menu_open(false)
	await _wait(0.4)
	# Notifications (toasts) visibles, sans les effacer avant la prise.
	hud.root.visible = true
	hud._on_toast_card("CLIENT PERDU", "Alice a perdu patience et quitte l'atelier", "−12 rép.", "warning")
	hud._on_toast("Objectif atteint : +150 € · +2 rép.", "reward")
	hud._on_toast("Nouvel équipement : Étagère — +2 % qualité, +3 s patience.", "success")
	await _wait(0.3)
	await _shot("51_notifications", false)
	_clear_toasts()
	world.focus_camera_on(Vector3(2.0, 0.5, 8.0), 1.75)
	game.set_time_of_day("dusk")
	await _wait(1.0)
	await _shot("40_boutique_complete_crepuscule")
	game.set_time_of_day("night")
	game.set_weather(GameContent.WEATHER_RAIN)
	await _wait(1.1)
	await _shot("41_boutique_complete_nuit_pluie")
	game.set_weather(GameContent.WEATHER_CLEAR)
	game.set_time_of_day("day")
	# ── 7. Popups tycoon : cadeau du jour et bonus de retour ───────────────
	hud.root.visible = true
	hud._open_daily_popup()
	await _wait(0.5)
	await _shot("63_popup_cadeau_jour")
	hud._on_daily_claim_pressed()
	await _wait(0.5)
	await _shot("65_popup_cadeau_recupere")
	hud._close_daily_popup()
	await _wait(0.3)
	game.last_offline_summary = {"repairs": 12, "clients": 12, "money": 540.0, "reputation": 1.16, "contracts": 1, "xp": 67, "elapsed": 1800.0, "staffed_benches": 1}
	hud._open_offline_popup()
	await _wait(0.5)
	await _shot("64_popup_bon_retour")
	hud._on_offline_dismiss_pressed()
	await _wait(0.3)
	if not _stage_errors.is_empty():
		printerr("Capture: échec(s) : ", ", ".join(_stage_errors))
		await _finish(1)
		return
	if not _commit_captures():
		await _finish(1)
		return
	print("Captures écrites dans : ", _out_dir, " (", CAPTURE_WIDTH, "×", CAPTURE_HEIGHT, ")")
	await _finish(0)

func _finish(code: int) -> void:
	if code != 0:
		_remove_staging()
	if _scene != null and is_instance_valid(_scene):
		_scene.queue_free()
	await process_frame
	await process_frame
	var cleaner := TycoonGame.new()
	cleaner.delete_save_files()
	cleaner.free()
	quit(code)

func _prepare_staging() -> void:
	## Les captures sont écrites dans un sous-dossier temporaire puis installées d'un coup
	## après vérification : un échec ou une interruption laisse le dossier de référence intact.
	_staging_dir = _out_dir.path_join(".capture_staging")
	_remove_staging()
	DirAccess.make_dir_recursive_absolute(_staging_dir)
	_written_shots.clear()

func _remove_staging() -> void:
	if _staging_dir == "":
		return
	var dir := DirAccess.open(_staging_dir)
	if dir != null:
		dir.list_dir_begin()
		var f := dir.get_next()
		while f != "":
			if not dir.current_is_dir():
				dir.remove(f)
			f = dir.get_next()
		dir.list_dir_end()
	DirAccess.remove_absolute(_staging_dir)

func _commit_captures() -> bool:
	if not _stage_errors.is_empty() or _written_shots.size() != EXPECTED_SHOTS:
		printerr("Capture: génération incomplète (%d/%d), dossier de sortie inchangé." % [_written_shots.size(), EXPECTED_SHOTS])
		return false
	var out := DirAccess.open(_out_dir)
	if out == null:
		printerr("Capture: dossier de sortie inaccessible.")
		return false
	# 1. Copie complète des nouvelles vues en .tmp sans toucher aux anciennes captures.
	var staged: Array = []
	for raw_name in _written_shots:
		var fname := str(raw_name) + ".png"
		var tmp := fname + ".tmp"
		if DirAccess.copy_absolute(_staging_dir.path_join(fname), _out_dir.path_join(tmp)) != OK:
			printerr("Capture: impossible de préparer ", fname, ".")
			_abort_staged_files(out, staged)
			_stage_errors.append("installation " + fname)
			return false
		staged.append(tmp)
	# 2. Toutes les copies sont prêtes : remplace les anciennes captures numérotées.
	_clean_previous_captures()
	for i in _written_shots.size():
		var final_name := str(_written_shots[i]) + ".png"
		var tmp_name := str(staged[i])
		if out.rename(tmp_name, final_name) != OK:
			if DirAccess.copy_absolute(_out_dir.path_join(tmp_name), _out_dir.path_join(final_name)) != OK:
				printerr("Capture: impossible d'installer ", final_name, ".")
				_abort_staged_files(out, staged)
				_stage_errors.append("installation " + final_name)
				return false
			out.remove(tmp_name)
	_remove_staging()
	return true

func _abort_staged_files(out: DirAccess, staged: Array) -> void:
	for raw_tmp in staged:
		out.remove(str(raw_tmp))

func _clean_previous_captures() -> void:
	## Retire les anciennes captures numérotées du dossier de sortie pour éviter les restes.
	var dir := DirAccess.open(_out_dir)
	if dir == null:
		return
	var removed := 0
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not dir.current_is_dir() and f.ends_with(".png") and f.length() > 4 and f.substr(0, 2).is_valid_int() and f[2] == "_":
			if dir.remove(f) == OK:
				removed += 1
		f = dir.get_next()
	dir.list_dir_end()
	if removed > 0:
		print("Anciennes captures retirées : ", removed)

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _arm_row(tab: String, key: String) -> bool:
	## Arme une ligne réelle du menu courant (même chemin que le clic joueur).
	for row in game.get_menu_rows(tab):
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str((row as Dictionary).get("key", "")) != key:
			continue
		var act: Callable = (row as Dictionary).get("action", Callable())
		hud._on_row_pressed(key, act, bool((row as Dictionary).get("no_autosave", false)), bool((row as Dictionary).get("danger", false)), str((row as Dictionary).get("title", key)), str((row as Dictionary).get("price", "")), str((row as Dictionary).get("button", "")))
		return true
	return false

func _arm_employee_secondary(room_id: String) -> bool:
	## Arme l'action secondaire (licenciement) de la première carte employé de la pièce.
	for row in game.get_room_staff_rows(room_id):
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var r: Dictionary = row
		if str(r.get("secondary_key", "")) == "":
			continue
		var key := str(r.secondary_key)
		hud._on_row_pressed(key, r.get("secondary_action", Callable()), bool(r.get("secondary_no_autosave", false)), bool(r.get("secondary_danger", true)), str(r.get("secondary_title", key)), "", str(r.get("secondary_button", "LICENCIER")), true)
		return true
	return false

func _focus_and_shot(point: Vector3, zoom_level: float, shot_name: String) -> void:
	world.focus_camera_on(point, zoom_level)
	await _wait(0.9)
	await _shot(shot_name)

func _capture_bench_tiers() -> void:
	## Trois vues du même établi, même cadrage exact et sans personnage ni appareil :
	## seuls le palier (Basique, Pro, Expert), sa couleur et ses équipements changent.
	## Un BenchVisual temporaire reprend la position réelle de bench_1 dans l'Accueil.
	var slot := game.slot_def("bench_1")
	if slot.is_empty():
		_stage_errors.append("emplacement bench_1 introuvable pour les vues de palier")
		return
	var floor_y := game.slot_floor_y("bench_1")
	var pos := game.slot_world_pos("bench_1")
	var bench_pos := Vector3(pos.x, floor_y, pos.y)
	var benches_visible := world.benches_root.visible
	var characters_visible := world.characters_root.visible
	var customers_visible := world.customers_root.visible
	world.benches_root.visible = false
	world.characters_root.visible = false
	world.customers_root.visible = false
	game.set_time_of_day("day")
	game.set_weather(GameContent.WEATHER_CLEAR)
	var capture_bench := BenchVisual.new(str(slot.get("label", "Établi 1")))
	capture_bench.name = "CaptureBenchTier"
	capture_bench.position = bench_pos
	world.add_child(capture_bench)
	world.focus_camera_on(Vector3(bench_pos.x, floor_y + 1.02, bench_pos.z), 0.16)
	# Fixe la caméra sur sa cible finale : les trois vues ont exactement le même fond.
	world.cam_target = world.cam_focus_target
	world.cam_zoom = world.cam_zoom_target
	world._update_camera()
	await _wait(0.9)
	var tiers := [
		[0, "69_etabli_basique"],
		[1, "70_etabli_pro"],
		[2, "71_etabli_expert"],
	]
	for raw_tier in tiers:
		var entry: Array = raw_tier
		var tier_idx := int(entry[0])
		var tier: Dictionary = game.c.bench_tiers[tier_idx]
		capture_bench.set_tier(tier_idx, str(tier.name), tier.color)
		await _wait(0.25)
		await _shot(str(entry[1]))
	capture_bench.queue_free()
	await process_frame
	await process_frame
	world.benches_root.visible = benches_visible
	world.characters_root.visible = characters_visible
	world.customers_root.visible = customers_visible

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
	await process_frame
	await RenderingServer.frame_post_draw
	var img := _capture_viewport.get_texture().get_image()
	if img == null:
		printerr("Capture impossible : ", shot_name)
		_stage_errors.append("capture " + shot_name)
		return
	if img.get_width() != CAPTURE_WIDTH or img.get_height() != CAPTURE_HEIGHT:
		printerr("Format inattendu pour ", shot_name, " : ", img.get_width(), "x", img.get_height())
		_stage_errors.append("format " + shot_name)
		return
	var path := _staging_dir.path_join(shot_name + ".png")
	var err := img.save_png(path)
	if err != OK:
		printerr("Échec d'écriture ", path, " (code ", err, ")")
		_stage_errors.append("écriture " + shot_name)
	else:
		_written_shots.append(shot_name)
		print("  capture ", shot_name, " ", img.get_width(), "x", img.get_height())

# ───────────────────────────── Galerie personnages ─────────────────────────────

func _enter_gallery_mode() -> void:
	hud.root.visible = false
	world.rooms_root.visible = false
	world.props_root.visible = false
	world.benches_root.visible = false
	world.characters_root.visible = false
	world.customers_root.visible = false

func _exit_gallery_mode() -> void:
	if _gallery_root != null and is_instance_valid(_gallery_root):
		_gallery_root.queue_free()
	_gallery_root = null
	world.rooms_root.visible = true
	world.props_root.visible = true
	world.benches_root.visible = true
	world.characters_root.visible = true
	world.customers_root.visible = true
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
	## État complet du jeu actuel : Siège Social, 5 paliers, 4 formations + 6 outils,
	## niveau joueur max, 11 pièces avec tous leurs modules, caisse Pro, 12 établis Expert,
	## 12 techniciens (grades variés), 4 hôtes d'accueil et les 5 contrats actifs.
	game.add_full_money()
	game.add_full_reputation()
	for i in game.c.shop_levels.size() - 1:
		_must(game.upgrade_shop(), "boutique palier %d" % (i + 2))
	_must(game.shop_level_index == game.c.shop_levels.size() - 1, "Siège Social non atteint")
	for t in game.c.trainings:
		_must(game.complete_training(str(t.id)), "formation " + str(t.id))
	for d in game.c.tools:
		_must(game.purchase_tool(str(d.id)), "outil " + str(d.id))
	game.xp = TycoonGame.XP_FOR_MAX_LEVEL
	game.level = game.level_from_xp(game.xp)
	game._notify()
	_must(game.level == TycoonGame.PLAYER_LEVEL_MAX, "niveau joueur max non atteint")
	# Déblocage progressif des 10 autres pièces avec leurs prérequis et tous leurs modules.
	for pass_i in 12:
		game.add_full_money()
		game.add_full_reputation()
		for room in game.c.rooms:
			var rid := str(room.id)
			if not game.unlocked_rooms.has(rid) and game.can_unlock_room(rid):
				_must(game.unlock_room(rid), "déblocage " + rid)
			if game.unlocked_rooms.has(rid):
				while game.can_purchase_room_item(rid):
					_must(game.purchase_room_item(rid), "module " + rid)
	for room in game.c.rooms:
		var rid := str(room.id)
		_must(game.unlocked_rooms.has(rid), "pièce verrouillée " + rid)
		_must(game.get_room_progress(rid) == game.get_room_max_progress(rid), "modules incomplets " + rid)
	game.add_full_money()
	game.add_full_reputation()
	# Caisse Pro (2 niveaux).
	for i in game.c.cash_desk_levels.size() - 1:
		_must(game.upgrade_cash_desk(), "caisse palier %d" % (i + 2))
	_must(game.cash_desk_level == game.c.cash_desk_levels.size() - 1, "Caisse Pro non atteinte")
	# 12 établis (emplacements 1 à 12) puis 12 techniciens.
	var bench_guard := 0
	while game.purchase_workbench() and bench_guard < 20:
		bench_guard += 1
	_must(game.bench_levels.size() == game.c.bench_slots.size(), "établis incomplets (%d/%d)" % [game.bench_levels.size(), game.c.bench_slots.size()])
	for i in game.c.bench_slots.size():
		_must(game.hire_technician("tech_apprentice"), "embauche technicien %d" % (i + 1))
	_must(game.hired_tech_count() == game.c.bench_slots.size(), "techniciens incomplets (%d)" % game.hired_tech_count())
	# Tous les établis au palier Expert (2 améliorations chacun).
	game.add_full_money()
	for bid in game.bench_levels.keys():
		for k in 2:
			_must(game.upgrade_workbench(str(bid)), "établi Expert " + str(bid))
	# Grades variés pour la carte employés : 1 Expert, 1 Technicien, le reste Apprenti.
	var tech_ids: Array = []
	for emp in game.tech_employees():
		tech_ids.append(str(emp.id))
	if tech_ids.size() >= 1:
		_must(game.promote_technician("tech_technician", str(tech_ids[0])), "promotion technicien 1")
		_must(game.promote_technician("tech_expert", str(tech_ids[0])), "promotion expert 1")
	if tech_ids.size() >= 2:
		_must(game.promote_technician("tech_technician", str(tech_ids[1])), "promotion technicien 2")
	# 4 hôtes d'accueil (Siège Social + Caisse Pro) et 1 Réceptionniste.
	game.add_full_money()
	game.add_full_reputation()
	for i in game.c.cash_desk_levels[game.cash_desk_level].max_cashiers:
		_must(game.hire_cashier("cashier_host"), "embauche hôte %d" % (i + 1))
	var cash_ids: Array = []
	for emp in game.cashier_employees():
		cash_ids.append(str(emp.id))
	_must(cash_ids.size() == 4, "hôtes d'accueil incomplets (%d)" % cash_ids.size())
	if cash_ids.size() >= 1:
		_must(game.promote_cashier("cashier_receptionist", str(cash_ids[0])), "promotion réceptionniste")
	# Les 5 contrats uniques actifs.
	for ct in game.c.contracts:
		_must(game.start_contract(str(ct.id)), "contrat " + str(ct.id))
	game.add_full_money()
	game._notify()
