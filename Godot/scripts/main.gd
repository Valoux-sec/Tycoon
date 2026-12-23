extends Node3D
## Point d'entrée du jeu : assemble la simulation, le monde 3D et l'interface,
## lance le chargement de la sauvegarde et gère l'autosauvegarde.
## Sur desktop, la fenêtre est imposée en portrait 9:16 (l'interface est conçue pour 720×1280).

const PORTRAIT_ASPECT := 9.0 / 16.0
const PORTRAIT_WIDTH_RATIO_MAX := 0.60
const DESKTOP_WINDOW_BASE := Vector2i(540, 960)
const DESKTOP_DRIVERS := ["Windows", "macOS", "X11", "Wayland"]

var game: TycoonGame
var world: ShopWorld
var hud: GameHUD
var _autosave_timer: float = 0.0
var _quitting: bool = false
var _enforcing_portrait: bool = false

static func is_portrait_window_size(size: Vector2i) -> bool:
	## Vrai pour une fenêtre nettement plus haute que large (9:16 ou plus étroite, tolérance 0,60).
	if size.x <= 0 or size.y <= 0 or size.y <= size.x:
		return false
	return float(size.x) / float(size.y) <= PORTRAIT_WIDTH_RATIO_MAX

static func portrait_window_target(current: Vector2i, usable: Vector2i) -> Vector2i:
	## Taille cible desktop : conserve la fenêtre si elle est déjà portrait et tient dans l'écran,
	## sinon impose un portrait 9:16 (540×960 de base) réduit si l'écran est plus petit.
	var fits := current.x > 0 and current.y > 0
	if usable.x > 0:
		fits = fits and current.x <= usable.x
	if usable.y > 0:
		fits = fits and current.y <= usable.y
	if fits and is_portrait_window_size(current):
		return current
	var height := float(DESKTOP_WINDOW_BASE.y)
	if usable.y > 0:
		height = minf(height, float(usable.y))
	var width := height * PORTRAIT_ASPECT
	if usable.x > 0 and width > float(usable.x):
		width = float(usable.x)
		height = width / PORTRAIT_ASPECT
	return Vector2i(maxi(1, int(round(width))), maxi(1, int(round(height))))

func _desktop_window_managed() -> bool:
	return DESKTOP_DRIVERS.has(DisplayServer.get_name())

func _enforce_portrait_window() -> void:
	if not _desktop_window_managed():
		return
	var window := get_window()
	if window == null:
		return
	var screen := DisplayServer.window_get_current_screen()
	var usable_rect := DisplayServer.screen_get_usable_rect(screen)
	var usable := usable_rect.size
	if usable.x <= 0 or usable.y <= 0:
		usable = window.size
	var target := portrait_window_target(window.size, usable)
	if target == window.size:
		return
	_enforcing_portrait = true
	window.size = target
	if usable_rect.size.x > 0 and usable_rect.size.y > 0:
		window.position = usable_rect.position + (usable_rect.size - target) / 2
	_enforcing_portrait = false

func _on_window_size_changed() -> void:
	if _enforcing_portrait:
		return
	call_deferred("_enforce_portrait_window")

func _ready() -> void:
	_enforce_portrait_window()
	var win := get_window()
	if win != null and not win.size_changed.is_connected(_on_window_size_changed):
		win.size_changed.connect(_on_window_size_changed)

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
