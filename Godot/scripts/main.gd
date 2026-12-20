extends Node3D
## Point d'entrée du jeu : assemble la simulation, le monde 3D et l'interface,
## lance le chargement de la sauvegarde et gère l'autosauvegarde.

var game: TycoonGame
var world: ShopWorld
var hud: GameHUD
var _autosave_timer: float = 0.0
var _quitting: bool = false

func _ready() -> void:
	game = TycoonGame.new()
	game.name = "Game"
	add_child(game)
	game.setup()

	world = ShopWorld.new()
	world.name = "World"
	add_child(world)
	world.setup(game)

	hud = GameHUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(game, world)

	world.room_clicked.connect(hud.open_room)
	game.world_attached = true
	game.boot()

	get_tree().auto_accept_quit = false

func _process(delta: float) -> void:
	if game == null or world == null or hud == null:
		return
	world.input_locked = hud.blocks_world_input()
	world.game_speed = game.time_multiplier
	game.tick(delta * game.time_multiplier)
	_autosave_timer += delta
	if _autosave_timer >= 30.0:
		_autosave_timer = 0.0
		game.save_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_and_quit()

func _save_and_quit() -> void:
	if _quitting:
		return
	_quitting = true
	if game != null and not game.c.is_empty():
		game.save_game()
	get_tree().quit()

func _exit_tree() -> void:
	if not _quitting and game != null and not game.c.is_empty():
		game.save_game()
