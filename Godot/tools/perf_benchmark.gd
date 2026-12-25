extends SceneTree

const TestHelpers := preload("res://tests/test_helpers.gd")
## Banc de mesure reproductible de la partie complète chargée, en rendu réel Vulkan.
## Rejoue une partie complète (Siège Social, 12 établis Expert, 12 techniciens,
## 4 hôtes, 11 pièces avec tous leurs modules, 5 contrats), recharge la sauvegarde
## dédiée, puis mesure FPS, temps d'image, draw calls, primitives et objets dans
## trois vues fixes : défaut avec HUD, zoom accueil bondé, grande vue du complexe.
##
## Usage depuis la racine du dépôt :
##   GODOT="M:/Projets/Tycoon/Godot/.godot/godot-tools/Godot_v4.8-stable_win64_console.exe"
##   "$GODOT" --path Godot --rendering-driver vulkan \
##     --script res://tools/perf_benchmark.gd -- --label avant
##
## Options après `--` :
##   --label <nom>       nom de la mesure (défaut : mesure)
##   --duration <s>      durée de chaque vue en secondes, 0.5 à 120 (défaut : 8)
##   --history <chemin>  fichier JSON d'historique (défaut : user://perf_benchmark_history.json)
##   --help              affiche cette aide
##
## Chaque exécution ajoute sa mesure à l'historique, puis affiche les écarts de FPS
## et de draw calls par rapport à la mesure précédente et à la première mesure de
## l'historique (la référence). Pour repartir d'une nouvelle référence, changer de
## fichier avec `--history`.
##
## Isolation : sauvegarde dédiée user://perf_benchmark_save.json, supprimée au début
## et à la fin. La vraie sauvegarde user://savegame.json n'est jamais touchée.
## Le rendu headless est refusé : les draw calls et le temps d'image mesurés ici
## n'ont de sens qu'avec une vraie fenêtre Vulkan (vsync désactivée, Engine.max_fps=0).
## Le driver et le renderer réels sont enregistrés et comparés entre mesures.
## La partie reste vivante pendant la mesure : les effectifs sont enregistrés avant et
## après chaque vue et signalés dans la comparaison s'ils diffèrent. De petits écarts
## (quelques % de FPS, ~1–2 % de draw calls) peuvent être du bruit d'exécution ; allonger
## --duration pour vérifier un gain faible.

const HISTORY_VERSION := 1
const BENCH_SAVE := "user://perf_benchmark_save.json"
const DEFAULT_HISTORY := "user://perf_benchmark_history.json"
const DEFAULT_DURATION := 8.0
const SCENARIOS := [
	{"id": "defaut_hud", "mode": "reset", "point": Vector3.ZERO, "zoom": 1.0},
	{"id": "zoom_accueil", "mode": "focus", "point": Vector3(-0.2, 0.78, -2.5), "zoom": 0.38},
	{"id": "grande_vue", "mode": "focus", "point": Vector3(2.0, 0.5, 8.0), "zoom": 1.75},
]

var _label: String = "mesure"
var _duration: float = DEFAULT_DURATION
var _history_path: String = DEFAULT_HISTORY
var _history: Dictionary = {}
var _arg_errors: Array = []
var _errors: Array = []
var _help: bool = false

var _scene: Node
var game: TycoonGame
var hud: GameHUD
var world: ShopWorld

func _initialize() -> void:
	_parse_args()
	if _help:
		_print_usage()
		quit(0)
		return
	if not _arg_errors.is_empty():
		for err in _arg_errors:
			printerr("[BENCH] " + str(err))
		_print_usage()
		quit(1)
		return
	TycoonGame.save_path = BENCH_SAVE
	_run.call_deferred()

func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var arg := str(args[i])
		match arg:
			"--help", "-h":
				_help = true
			"--label":
				if i + 1 >= args.size():
					_arg_errors.append("--label attend un nom")
				else:
					i += 1
					_label = str(args[i]).strip_edges()
					if _label == "":
						_arg_errors.append("--label ne peut pas être vide")
			"--duration":
				if i + 1 >= args.size():
					_arg_errors.append("--duration attend un nombre de secondes")
				else:
					i += 1
					var raw := str(args[i])
					if not raw.is_valid_float():
						_arg_errors.append("--duration attend un nombre (reçu : %s)" % raw)
					else:
						_duration = float(raw)
						if _duration < 0.5 or _duration > 120.0:
							_arg_errors.append("--duration doit être entre 0.5 et 120 secondes")
			"--history":
				if i + 1 >= args.size():
					_arg_errors.append("--history attend un chemin de fichier")
				else:
					i += 1
					_history_path = str(args[i]).strip_edges()
					if _history_path == "":
						_arg_errors.append("--history ne peut pas être vide")
			_:
				_arg_errors.append("argument inconnu : %s" % arg)
		i += 1

func _print_usage() -> void:
	print("Usage : godot --path Godot --rendering-driver vulkan --script res://tools/perf_benchmark.gd -- [options]")
	print("  --label <nom>       nom de la mesure (défaut : mesure)")
	print("  --duration <s>      durée de chaque vue en secondes, 0.5 à 120 (défaut : %.0f)" % DEFAULT_DURATION)
	print("  --history <chemin>  fichier JSON d'historique (défaut : %s)" % DEFAULT_HISTORY)
	print("  --help              affiche cette aide")

func _must(ok: bool, what: String) -> void:
	if not ok:
		_errors.append(what)

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _clean_bench_save() -> void:
	var cleaner := TycoonGame.new()
	cleaner.delete_save_files()
	cleaner.free()

func _load_history() -> bool:
	if not FileAccess.file_exists(_history_path):
		_history = {"version": HISTORY_VERSION, "runs": []}
		return true
	var text := FileAccess.get_file_as_string(_history_path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_errors.append("historique illisible : %s (utiliser --history avec un autre fichier)" % _history_path)
		return false
	var data: Dictionary = parsed
	if int(data.get("version", 0)) != HISTORY_VERSION or typeof(data.get("runs")) != TYPE_ARRAY:
		_errors.append("format d'historique non pris en charge : %s (version attendue : %d)" % [_history_path, HISTORY_VERSION])
		return false
	var runs: Array = data.get("runs")
	for i in runs.size():
		if typeof(runs[i]) != TYPE_DICTIONARY:
			_errors.append("historique illisible (mesure %d) : %s" % [i + 1, _history_path])
			return false
		var entry: Dictionary = runs[i]
		if typeof(entry.get("scenarios")) != TYPE_ARRAY:
			_errors.append("historique illisible (scénarios de la mesure %d) : %s" % [i + 1, _history_path])
			return false
		for raw_sc in entry.get("scenarios"):
			if typeof(raw_sc) != TYPE_DICTIONARY:
				_errors.append("historique illisible (scénario de la mesure %d) : %s" % [i + 1, _history_path])
				return false
			var scenario: Dictionary = raw_sc
			if typeof(scenario.get("id")) != TYPE_STRING:
				_errors.append("historique illisible (identifiant de vue, mesure %d) : %s" % [i + 1, _history_path])
				return false
			for key in ["fps_avg", "fps_1pct_low", "frame_ms_avg", "draw_calls_avg"]:
				var value = scenario.get(key)
				if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
					_errors.append("historique illisible (%s, mesure %d) : %s" % [key, i + 1, _history_path])
					return false
	_history = data
	return true

func _write_history() -> bool:
	var abs_dst := ProjectSettings.globalize_path(_history_path)
	var base_dir := abs_dst.get_base_dir()
	if base_dir != "":
		DirAccess.make_dir_recursive_absolute(base_dir)
	var tmp_path := _history_path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		_errors.append("écriture de l'historique impossible : %s" % tmp_path)
		return false
	file.store_string(JSON.stringify(_history, "\t"))
	file.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_old := abs_dst + ".old"
	var rotated_old := false
	if FileAccess.file_exists(_history_path):
		if FileAccess.file_exists(abs_dst + ".old"):
			DirAccess.remove_absolute(abs_old)
		var rot_err := DirAccess.rename_absolute(abs_dst, abs_old)
		if rot_err != OK:
			DirAccess.remove_absolute(abs_tmp)
			_errors.append("sauvegarde de l'historique précédent impossible (%d) : %s" % [rot_err, _history_path])
			return false
		rotated_old = true
	var ren_err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if ren_err != OK:
		if rotated_old:
			DirAccess.rename_absolute(abs_old, abs_dst)
		DirAccess.remove_absolute(abs_tmp)
		_errors.append("renommage de l'historique impossible (%d) : %s" % [ren_err, _history_path])
		return false
	if rotated_old:
		DirAccess.remove_absolute(abs_old)
	return true

func _conditions() -> Dictionary:
	return {
		"godot": str(Engine.get_version_info().get("string", "?")),
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"display": DisplayServer.get_name(),
		"window": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"viewport": "%dx%d" % [int(root.get_visible_rect().size.x), int(root.get_visible_rect().size.y)],
		"msaa_3d": int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0)),
		"vsync_mode": DisplayServer.window_get_vsync_mode(),
	}

func _conditions_differences(current: Dictionary, reference: Dictionary) -> Array:
	var diffs: Array = []
	for key in ["godot", "renderer", "driver", "gpu", "display", "window", "viewport", "msaa_3d", "vsync_mode"]:
		if current.get(key) != reference.get(key):
			diffs.append("%s (%s -> %s)" % [key, str(reference.get(key)), str(current.get(key))])
	return diffs

func _spawn_main() -> bool:
	_scene = load("res://scenes/Main.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await process_frame
	game = _scene.get("game")
	hud = _scene.get("hud")
	world = _scene.get("world")
	return game != null and hud != null and world != null

func _shutdown_scene() -> void:
	if _scene != null and is_instance_valid(_scene):
		_scene.queue_free()
	await process_frame
	await process_frame
	_scene = null
	game = null
	hud = null
	world = null

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("[BENCH] rendu headless interdit : lancer avec --rendering-driver vulkan dans une vraie fenêtre.")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if not _load_history():
		await _finish(1)
		return
	var cond := _conditions()
	print("[BENCH] Godot=%s renderer=%s driver=%s vsync_mode=%d" % [str(cond.get("godot", "?")), str(cond.get("renderer", "?")), str(cond.get("driver", "?")), int(cond.get("vsync_mode", -1))])
	print("[BENCH] conditions : GPU=%s fenêtre=%s viewport_visible=%s msaa_3d=%d" % [str(cond.get("gpu", "")), str(cond.get("window", "")), str(cond.get("viewport", "")), int(cond.get("msaa_3d", 0))])
	if str(cond.get("driver", "")) != "vulkan" or str(cond.get("renderer", "")) != "forward_plus":
		print("[BENCH] ATTENTION hors référence Vulkan/Forward+ : driver=%s renderer=%s" % [str(cond.get("driver", "?")), str(cond.get("renderer", "?"))])
	print("[BENCH] mesure « %s » | %.1f s par vue | historique=%s (%d mesure(s))" % [_label, _duration, _history_path, (_history.get("runs", []) as Array).size()])
	_clean_bench_save()
	# ── Phase 1 : nouvelle partie complète, sauvegarde dédiée ──
	if not await _spawn_main():
		_errors.append("Main.tscn non chargé (phase 1)")
		await _finish(1)
		return
	hud.root.visible = false
	game.time_multiplier = 0.0
	await _wait(0.4)
	_stage_full_shop()
	if not _errors.is_empty():
		await _finish(1)
		return
	if not game.save_game():
		_errors.append("sauvegarde dédiée non écrite")
	if not _errors.is_empty():
		await _finish(1)
		return
	await _shutdown_scene()
	# ── Phase 2 : rechargement réel de la sauvegarde ──
	if not await _spawn_main():
		_errors.append("Main.tscn non chargé (phase 2)")
		await _finish(1)
		return
	_scene.set("_autosave_timer", -100000000.0)
	for popup_name in ["daily_popup", "offline_popup", "save_warning_popup"]:
		var popup = hud.get(popup_name)
		if popup != null and popup is CanvasItem:
			(popup as CanvasItem).visible = false
	if hud.has_method("hide_tutorial_pointer"):
		hud.hide_tutorial_pointer()
	hud.root.visible = true
	_validate_reloaded_state()
	if not _errors.is_empty():
		await _finish(1)
		return
	print("[BENCH] sauvegarde rechargée : boutique=%d établis=%d techniciens=%d hôtes=%d pièces=%d contrats=%d" % [game.shop_level_index, game.bench_levels.size(), game.tech_employees().size(), game.cashier_employees().size(), game.unlocked_rooms.size(), game.contracts_active.size()])
	# Monte en charge : personnel aux postes puis clients au maximum.
	game.time_multiplier = 4.0
	var waited := 0.0
	while not game.has_any_staffed_bench() and waited < 8.0:
		await _wait(0.5)
		waited += 0.5
	await _wait(2.0)
	var injected := _inject_max_customers()
	await _wait(6.0)
	game.time_multiplier = 1.0
	await _wait(2.0)
	print("[BENCH] chargement acteurs : injectés=%d staffés=%s | %s" % [injected, str(game.has_any_staffed_bench()), _state_text()])
	var scenarios_out: Array = []
	for raw_sc in SCENARIOS:
		var sc: Dictionary = raw_sc
		scenarios_out.append(await _measure_scenario(str(sc.get("id", "")), sc))
	if not _errors.is_empty():
		await _finish(1)
		return
	var run := {
		"label": _label,
		"timestamp": Time.get_datetime_string_from_system(),
		"duration_s": _duration,
		"conditions": cond,
		"scenarios": scenarios_out,
	}
	_print_result(run)
	var runs: Array = _history.get("runs", [])
	var previous: Dictionary = {}
	var reference: Dictionary = {}
	var previous_is_reference := false
	if runs.size() > 0:
		previous = runs[runs.size() - 1]
		reference = runs[0]
		previous_is_reference = runs.size() == 1
	runs.append(run)
	_history["runs"] = runs
	_history["version"] = HISTORY_VERSION
	if previous.is_empty():
		print("[BENCH] première mesure de cet historique : elle devient la référence.")
	else:
		_print_comparison("Comparaison avec la mesure précédente « %s » (%s)" % [str(previous.get("label", "")), str(previous.get("timestamp", ""))], previous, run)
		if not previous_is_reference:
			_print_comparison("Comparaison avec la référence « %s » (%s)" % [str(reference.get("label", "")), str(reference.get("timestamp", ""))], reference, run)
		print("[BENCH] rappel : partie vivante, de petits écarts peuvent être du bruit d'exécution (allonger --duration pour un gain faible).")
	if _write_history():
		print("[BENCH] historique enregistré : %s (%d mesure(s))" % [_history_path, runs.size()])
	await _finish(0)

func _measure_scenario(scenario_id: String, sc: Dictionary) -> Dictionary:
	if str(sc.get("mode", "reset")) == "reset":
		world.reset_camera()
	else:
		world.focus_camera_on(sc.get("point", Vector3.ZERO) as Vector3, float(sc.get("zoom", 1.0)))
	await _wait(1.5)
	# Complète les clients avant chaque scénario pour garder une charge comparable.
	_inject_max_customers()
	await _wait(1.5)
	var state_before := _state_dict()
	var frame_ms: Array = []
	var dcs: Array = []
	var prims: Array = []
	var objs: Array = []
	var t0 := Time.get_ticks_usec()
	var prev := t0
	var limit := int(_duration * 1000000.0)
	var frames := 0
	while true:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if now - t0 >= limit:
			break
		frame_ms.append(float(now - prev) / 1000.0)
		prev = now
		frames += 1
		dcs.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		objs.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
	var state_after := _state_dict()
	if frames <= 0:
		_errors.append("aucune frame mesurée pour %s" % scenario_id)
		return {}
	var sum_ms := 0.0
	var dc_sum := 0
	var dc_min := 1 << 30
	var dc_max := 0
	var pr_sum := 0
	var ob_sum := 0
	for i in frames:
		sum_ms += float(frame_ms[i])
		var dc := int(dcs[i])
		dc_sum += dc
		dc_min = mini(dc_min, dc)
		dc_max = maxi(dc_max, dc)
		pr_sum += int(prims[i])
		ob_sum += int(objs[i])
	var sorted := frame_ms.duplicate()
	sorted.sort()
	var low_n := maxi(1, int(floor(float(frames) * 0.01)))
	var low_sum := 0.0
	for i in range(frames - low_n, frames):
		low_sum += float(sorted[i])
	var fps_avg := 1000.0 * float(frames) / sum_ms
	var fps_1pct_low := 1000.0 * float(low_n) / low_sum
	var p50 := float(sorted[frames / 2])
	var p95 := float(sorted[mini(frames - 1, int(floor(float(frames) * 0.95)))])
	var p99 := float(sorted[mini(frames - 1, int(floor(float(frames) * 0.99)))])
	var wall_s := float(Time.get_ticks_usec() - t0) / 1000000.0
	print("[MESURE] %s | %.1fs %d frames (%.2fs) | FPS moy=%.1f | 1%% low=%.1f | frame ms moy=%.2f p50=%.2f p95=%.2f p99=%.2f | draw calls moy=%.1f min=%d max=%d | primitives moy=%.0f | objets rendus moy=%.0f | avant: %s | fin: %s" % [scenario_id, _duration, frames, wall_s, fps_avg, fps_1pct_low, sum_ms / float(frames), p50, p95, p99, float(dc_sum) / float(frames), dc_min, dc_max, float(pr_sum) / float(frames), float(ob_sum) / float(frames), _state_text(state_before), _state_text(state_after)])
	return {
		"id": scenario_id,
		"frames": frames,
		"duration_s": wall_s,
		"fps_avg": fps_avg,
		"fps_1pct_low": fps_1pct_low,
		"frame_ms_avg": sum_ms / float(frames),
		"frame_ms_p50": p50,
		"frame_ms_p95": p95,
		"frame_ms_p99": p99,
		"draw_calls_avg": float(dc_sum) / float(frames),
		"draw_calls_min": dc_min,
		"draw_calls_max": dc_max,
		"primitives_avg": float(pr_sum) / float(frames),
		"objects_avg": float(ob_sum) / float(frames),
		"state_before": state_before,
		"state_after": state_after,
	}

func _validate_reloaded_state() -> void:
	## Contrôle que le rechargement a bien restauré toute la partie complète stagée.
	_must(game.shop_level_index == game.c.shop_levels.size() - 1, "rechargement : palier de boutique (%d)" % game.shop_level_index)
	for t in game.c.trainings:
		var tid := str((t as Dictionary).get("id", ""))
		_must(game.completed_trainings.has(tid), "rechargement : formation " + tid)
	for d in game.c.tools:
		var did := str((d as Dictionary).get("id", ""))
		_must(game.purchased_ids.has(did), "rechargement : outil " + did)
	_must(game.xp == TycoonGame.XP_FOR_MAX_LEVEL and game.level == TycoonGame.PLAYER_LEVEL_MAX, "rechargement : niveau joueur max (xp=%d niveau=%d)" % [game.xp, game.level])
	_must(game.cash_desk_level == game.c.cash_desk_levels.size() - 1, "rechargement : caisse Pro (%d)" % game.cash_desk_level)
	_must(game.bench_levels.size() == game.c.bench_slots.size(), "rechargement : établis (%d/%d)" % [game.bench_levels.size(), game.c.bench_slots.size()])
	for bid in game.bench_levels.keys():
		_must(int(game.bench_levels[bid]) == game.c.bench_tiers.size() - 1, "rechargement : établi Expert " + str(bid))
	var techs := game.tech_employees()
	_must(techs.size() == game.c.bench_slots.size(), "rechargement : techniciens (%d/%d)" % [techs.size(), game.c.bench_slots.size()])
	var tech_roles := {}
	for emp in techs:
		var role_id := str((emp as Dictionary).get("role_id", ""))
		tech_roles[role_id] = int(tech_roles.get(role_id, 0)) + 1
	_must(int(tech_roles.get("tech_expert", 0)) == 1 and int(tech_roles.get("tech_technician", 0)) == 1 and int(tech_roles.get("tech_apprentice", 0)) == techs.size() - 2, "rechargement : grades techniciens %s" % str(tech_roles))
	var cashiers := game.cashier_employees()
	_must(cashiers.size() == 4, "rechargement : hôtes (%d/4)" % cashiers.size())
	var cashier_roles := {}
	for emp in cashiers:
		var role_id := str((emp as Dictionary).get("role_id", ""))
		cashier_roles[role_id] = int(cashier_roles.get(role_id, 0)) + 1
	_must(int(cashier_roles.get("cashier_receptionist", 0)) == 1 and int(cashier_roles.get("cashier_host", 0)) == cashiers.size() - 1, "rechargement : grades hôtes %s" % str(cashier_roles))
	_must(game.unlocked_rooms.size() == game.c.rooms.size(), "rechargement : pièces débloquées (%d/%d)" % [game.unlocked_rooms.size(), game.c.rooms.size()])
	for room in game.c.rooms:
		var rid := str((room as Dictionary).get("id", ""))
		_must(game.unlocked_rooms.has(rid), "rechargement : pièce verrouillée " + rid)
		_must(game.get_room_progress(rid) == game.get_room_max_progress(rid), "rechargement : modules incomplets " + rid)
	_must(game.contracts_active.size() == game.c.contracts.size(), "rechargement : contrats (%d/%d)" % [game.contracts_active.size(), game.c.contracts.size()])
	for ct in game.c.contracts:
		var cid := str((ct as Dictionary).get("id", ""))
		_must(game.contracts_active.has(cid), "rechargement : contrat " + cid)

func _inject_max_customers() -> int:
	var injected := 0
	for i in 40:
		if not game.try_spawn_customer(true):
			break
		injected += 1
	for cust in game.customers:
		cust["arrival_timer"] = 0.0
		cust["arrived"] = true
	world._sync_all_customers(true)
	return injected

func _state_dict() -> Dictionary:
	return {
		"workers": world.workers.size(),
		"clients_vis": world.customer_vis.size(),
		"leaving": world.leaving_customers.size(),
		"clients_game": game.customers.size(),
		"jobs": game.bench_jobs.size(),
	}

func _state_text(state: Dictionary = {}) -> String:
	var s: Dictionary = state if not state.is_empty() else _state_dict()
	return "workers=%d clients_jeu=%d clients_vis=%d sortants=%d jobs=%d" % [int(s.get("workers", -1)), int(s.get("clients_game", -1)), int(s.get("clients_vis", -1)), int(s.get("leaving", -1)), int(s.get("jobs", -1))]

func _fmt_signed(value: float) -> String:
	var txt := "%.1f" % value
	return ("+" + txt) if value >= 0.0 else txt

func _state_diffs(reference_state: Dictionary, current_state: Dictionary) -> Array:
	var out: Array = []
	for key in ["workers", "clients_game", "clients_vis", "jobs"]:
		var a := int(reference_state.get(key, -1))
		var b := int(current_state.get(key, -1))
		if a != b:
			out.append("%s %d -> %d" % [key, a, b])
	return out

func _print_result(run: Dictionary) -> void:
	var cond: Dictionary = run.get("conditions", {})
	print("=== Résultat « %s » (%s) ===" % [str(run.get("label", "")), str(run.get("timestamp", ""))])
	print("  Godot %s | %s/%s | GPU %s | fenêtre %s | viewport %s | msaa_3d=%d | vsync=%d" % [str(cond.get("godot", "?")), str(cond.get("renderer", "?")), str(cond.get("driver", "?")), str(cond.get("gpu", "?")), str(cond.get("window", "?")), str(cond.get("viewport", "?")), int(cond.get("msaa_3d", 0)), int(cond.get("vsync_mode", -1))])
	print("  %-13s %9s %9s %9s %8s %8s %10s %7s" % ["Vue", "FPS moy", "1% low", "ms moy", "ms p50", "ms p95", "draw calls", "images"])
	for raw in run.get("scenarios", []):
		var s: Dictionary = raw
		print("  %-13s %9.1f %9.1f %9.2f %8.2f %8.2f %10.1f %7d" % [str(s.get("id", "")), float(s.get("fps_avg", 0.0)), float(s.get("fps_1pct_low", 0.0)), float(s.get("frame_ms_avg", 0.0)), float(s.get("frame_ms_p50", 0.0)), float(s.get("frame_ms_p95", 0.0)), float(s.get("draw_calls_avg", 0.0)), int(s.get("frames", 0))])

func _print_comparison(title: String, reference: Dictionary, current: Dictionary) -> void:
	print("=== %s ===" % title)
	var diffs := _conditions_differences(current.get("conditions", {}) as Dictionary, reference.get("conditions", {}) as Dictionary)
	if not diffs.is_empty():
		print("  ATTENTION conditions différentes : ", ", ".join(diffs))
	var dur_ref := float(reference.get("duration_s", 0.0))
	var dur_cur := float(current.get("duration_s", 0.0))
	if not is_equal_approx(dur_ref, dur_cur):
		print("  ATTENTION durée par vue différente : %.1f s -> %.1f s" % [dur_ref, dur_cur])
	var ref_map: Dictionary = {}
	for raw in reference.get("scenarios", []):
		var r: Dictionary = raw
		ref_map[str(r.get("id", ""))] = r
	for raw in current.get("scenarios", []):
		var c: Dictionary = raw
		var sid := str(c.get("id", ""))
		if not ref_map.has(sid):
			continue
		var r: Dictionary = ref_map[sid]
		var fps0 := float(r.get("fps_avg", 0.0))
		var fps1 := float(c.get("fps_avg", 0.0))
		var low0 := float(r.get("fps_1pct_low", 0.0))
		var low1 := float(c.get("fps_1pct_low", 0.0))
		var ms0 := float(r.get("frame_ms_avg", 0.0))
		var ms1 := float(c.get("frame_ms_avg", 0.0))
		var dc0 := float(r.get("draw_calls_avg", 0.0))
		var dc1 := float(c.get("draw_calls_avg", 0.0))
		var fps_pct := 0.0 if is_zero_approx(fps0) else (fps1 - fps0) / fps0 * 100.0
		var dc_pct := 0.0 if is_zero_approx(dc0) else (dc1 - dc0) / dc0 * 100.0
		print("  %-13s FPS %6.1f -> %6.1f (%s %%) | 1%% low %5.1f -> %5.1f | ms %5.2f -> %5.2f | draw calls %6.1f -> %6.1f (%s %%)" % [sid, fps0, fps1, _fmt_signed(fps_pct), low0, low1, ms0, ms1, dc0, dc1, _fmt_signed(dc_pct)])
		for phase in ["state_before", "state_after"]:
			var sd := _state_diffs(r.get(phase, {}) as Dictionary, c.get(phase, {}) as Dictionary)
			if not sd.is_empty():
				print("  ATTENTION effectifs %s (%s) : %s" % [sid, "avant" if phase == "state_before" else "fin", ", ".join(sd)])

func _stage_full_shop() -> void:
	## Reprend l'état complet de capture_screens.gd : Siège Social, 5 paliers,
	## 4 formations + 6 outils, niveau max, 11 pièces avec tous leurs modules,
	## caisse Pro, 12 établis Expert, 12 techniciens, 4 hôtes et 5 contrats actifs.
	TestHelpers.add_full_money(game)
	TestHelpers.add_full_reputation(game)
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
	for pass_i in 12:
		TestHelpers.add_full_money(game)
		TestHelpers.add_full_reputation(game)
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
	TestHelpers.add_full_money(game)
	TestHelpers.add_full_reputation(game)
	for i in game.c.cash_desk_levels.size() - 1:
		_must(game.upgrade_cash_desk(), "caisse palier %d" % (i + 2))
	_must(game.cash_desk_level == game.c.cash_desk_levels.size() - 1, "Caisse Pro non atteinte")
	var bench_guard := 0
	while game.purchase_workbench() and bench_guard < 20:
		bench_guard += 1
	_must(game.bench_levels.size() == game.c.bench_slots.size(), "établis incomplets (%d/%d)" % [game.bench_levels.size(), game.c.bench_slots.size()])
	for i in game.c.bench_slots.size():
		_must(game.hire_technician("tech_apprentice"), "embauche technicien %d" % (i + 1))
	_must(game.hired_tech_count() == game.c.bench_slots.size(), "techniciens incomplets (%d)" % game.hired_tech_count())
	TestHelpers.add_full_money(game)
	for bid in game.bench_levels.keys():
		for k in 2:
			_must(game.upgrade_workbench(str(bid)), "établi Expert " + str(bid))
	var tech_ids: Array = []
	for emp in game.tech_employees():
		tech_ids.append(str(emp.id))
	if tech_ids.size() >= 1:
		_must(game.promote_technician("tech_technician", str(tech_ids[0])), "promotion technicien 1")
		_must(game.promote_technician("tech_expert", str(tech_ids[0])), "promotion expert 1")
	if tech_ids.size() >= 2:
		_must(game.promote_technician("tech_technician", str(tech_ids[1])), "promotion technicien 2")
	TestHelpers.add_full_money(game)
	TestHelpers.add_full_reputation(game)
	for i in game.c.cash_desk_levels[game.cash_desk_level].max_cashiers:
		_must(game.hire_cashier("cashier_host"), "embauche hôte %d" % (i + 1))
	var cash_ids: Array = []
	for emp in game.cashier_employees():
		cash_ids.append(str(emp.id))
	_must(cash_ids.size() == 4, "hôtes d'accueil incomplets (%d)" % cash_ids.size())
	if cash_ids.size() >= 1:
		_must(game.promote_cashier("cashier_receptionist", str(cash_ids[0])), "promotion réceptionniste")
	for ct in game.c.contracts:
		_must(game.start_contract(str(ct.id)), "contrat " + str(ct.id))
	TestHelpers.add_full_money(game)
	game._notify()

func _finish(code: int) -> void:
	if not _errors.is_empty():
		printerr("[BENCH] erreurs : ", ", ".join(_errors))
		if code == 0:
			code = 1
	await _shutdown_scene()
	_clean_bench_save()
	quit(code)
