extends SceneTree
## Outil de diagnostic : scanne la grille de placement sur le contenu réel du jeu.
## Lecture seule (aucune sauvegarde n'est écrite). Code retour 0 si zéro erreur, 1 sinon.
## Usage : godot --headless --path Godot --script res://tools/grid_scan.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game := TycoonGame.new()
	game.name = "ScanGame"
	root.add_child(game)
	game.setup()
	# Lecture seule : load_game() ne réécrit jamais la sauvegarde.
	if not game.load_game():
		game.start_fresh(false)
	var world := ShopWorld.new()
	world.name = "ScanWorld"
	root.add_child(world)
	world.setup(game)
	await process_frame
	var report := world.scan_grid()
	if not bool(report.get("ok", false)):
		print("JSON: " + JSON.stringify(report, "\t"))
	world.queue_free()
	game.queue_free()
	await process_frame
	quit(0 if bool(report.get("ok", false)) else 1)
