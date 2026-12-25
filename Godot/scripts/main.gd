extends Node3D
## Point d'entrée du jeu : assemble la simulation, le monde 3D et l'interface,
## lance le chargement de la sauvegarde et gère l'autosauvegarde.
## Sur desktop, la fenêtre est imposée en portrait 9:16 (l'interface est conçue pour 720×1280).

const PORTRAIT_ASPECT := 9.0 / 16.0
const PORTRAIT_WIDTH_RATIO_MAX := 0.60
const DESKTOP_WINDOW_BASE := Vector2i(540, 960)
const DESKTOP_DRIVERS := ["Windows", "macOS", "X11", "Wayland"]
const AUTOSAVE_INTERVAL := 30.0
const QUIT_SAVE_FAILED_TEXT := "La sauvegarde a échoué.\nSi vous quittez maintenant, les actions non enregistrées seront perdues."
const QUIT_SAVE_RETRY_FAILED_TEXT := "La sauvegarde a encore échoué.\nSi vous quittez maintenant, les actions non enregistrées seront perdues."
const QUIT_SAVE_SUSPENDED_TEXT := "La sauvegarde est désactivée.\nSi vous quittez maintenant, les actions de cette session seront perdues."

var game: TycoonGame
var world: ShopWorld
var hud: GameHUD
var _autosave_timer: float = 0.0
var _paused_at := 0.0
var _autosave_failed_warned: bool = false
var _quitting: bool = false
var _quit_pending: bool = false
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
	_bind_hud_quit_signals()

	world.room_clicked.connect(hud.open_room)
	game.world_attached = true
	game.boot()

	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false

func _process(delta: float) -> void:
	if game == null or world == null or hud == null or _paused_at > 0.0:
		return
	world.input_locked = hud.blocks_world_input()
	world.game_speed = game.time_multiplier
	game.tick(delta * game.time_multiplier)
	_autosave_step(delta)

func _autosave_step(delta: float) -> void:
	## Autosave toutes les 30 s. Un échec d'écriture est signalé une seule fois par série
	## d'échecs, et signalé de nouveau après une sauvegarde réussie.
	if game == null or game.c.is_empty():
		return
	_autosave_timer += delta
	if _autosave_timer < AUTOSAVE_INTERVAL:
		return
	_autosave_timer = 0.0
	if game.is_save_suspended():
		return
	if game.save_game():
		_autosave_failed_warned = false
		return
	if _autosave_failed_warned:
		return
	_autosave_failed_warned = true
	game.notify_autosave_failure()

func _bind_hud_quit_signals() -> void:
	if hud == null:
		return
	if not hud.quit_retry_requested.is_connected(_on_quit_save_retry_requested):
		hud.quit_retry_requested.connect(_on_quit_save_retry_requested)
	if not hud.quit_without_save_confirmed.is_connected(_on_quit_without_save_confirmed):
		hud.quit_without_save_confirmed.connect(_on_quit_without_save_confirmed)
	if not hud.quit_cancel_requested.is_connected(_on_quit_cancel_requested):
		hud.quit_cancel_requested.connect(_on_quit_cancel_requested)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if hud != null and not hud.close_current_panel():
			request_quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED and not _quitting and not _quit_pending:
		if _paused_at == 0.0 and game != null and not game.is_save_suspended():
			_paused_at = Time.get_unix_time_from_system()
			_autosave_step(AUTOSAVE_INTERVAL)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_resume_workshop()

func _resume_workshop() -> void:
	# La reprise à chaud n'appelle pas boot(). Consommer l'absence une seule fois
	# et utiliser les mêmes règles et plafonds qu'au chargement d'une partie.
	var since := _paused_at
	_paused_at = 0.0
	if since <= 0.0 or game == null or _quitting or _quit_pending or game.is_save_suspended():
		return
	if game.apply_offline_progress(since):
		game.state_changed.emit()
		_autosave_step(AUTOSAVE_INTERVAL)

func request_quit() -> bool:
	## Tente d'enregistrer puis de fermer. En cas d'échec, prévient le joueur et reste ouvert.
	if _quitting:
		return true
	if _quit_pending:
		return false
	if game == null or game.c.is_empty():
		_finish_quit()
		return true
	if game.save_game():
		_finish_quit()
		return true
	_quit_pending = true
	if hud != null:
		hud.open_quit_save_failure(_quit_save_failure_text(false), not game.is_save_suspended())
	return false

func _quit_save_failure_text(retry: bool) -> String:
	if game != null and game.is_save_suspended():
		return QUIT_SAVE_SUSPENDED_TEXT
	return QUIT_SAVE_RETRY_FAILED_TEXT if retry else QUIT_SAVE_FAILED_TEXT

func _on_quit_save_retry_requested() -> void:
	if not _quit_pending or _quitting:
		return
	var saved := game == null or game.c.is_empty()
	if not saved and not game.is_save_suspended():
		saved = game.save_game()
	if saved:
		_finish_quit()
		return
	if hud != null:
		var can_retry := game != null and not game.is_save_suspended()
		hud.update_quit_save_failure(_quit_save_failure_text(true), can_retry)

func _on_quit_without_save_confirmed() -> void:
	if not _quit_pending or _quitting:
		return
	_finish_quit()

func _on_quit_cancel_requested() -> void:
	if _quitting:
		return
	_quit_pending = false
	if hud != null:
		hud.close_quit_save_failure()

func _finish_quit() -> void:
	_quitting = true
	_quit_pending = false
	if hud != null:
		hud.close_quit_save_failure()
	_commit_quit()

func _commit_quit() -> void:
	get_tree().quit()

func _exit_tree() -> void:
	if not _quitting and game != null and not game.c.is_empty():
		game.save_game()
