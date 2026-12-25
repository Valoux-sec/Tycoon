extends Node
## Trois effets courts. Le réglage est commun aux parties et indépendant de la sauvegarde.

const PREFS := "user://sound.cfg"
const DEFAULT_VOLUME := 55
const EFFECTS := {
	"click": preload("res://assets/audio/click.wav"),
	"coins": preload("res://assets/audio/coins.wav"),
	"parcel": preload("res://assets/audio/parcel.wav"),
}
const GAIN_DB := {"click": -8.0, "coins": -12.0, "parcel": -6.0}
const COOLDOWN_MS := {"click": 90, "coins": 4000, "parcel": 500}
var _prefs_path: String
var volume := DEFAULT_VOLUME
var _last_volume := DEFAULT_VOLUME
var _players := {}
var _next_play := {}
var _pending_save := false
var _save_timer: Timer

func setup(game: TycoonGame, prefs_path := PREFS) -> void:
	_prefs_path = prefs_path
	var config := ConfigFile.new()
	if config.load(_prefs_path) == OK:
		var value = config.get_value("audio", "volume", DEFAULT_VOLUME)
		if value is int:
			volume = clampi(value, 0, 100)
	for key in EFFECTS:
		var player := AudioStreamPlayer.new()
		player.name = key
		player.stream = EFFECTS[key]
		add_child(player)
		_players[key] = player
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.timeout.connect(_save)
	add_child(_save_timer)
	game.repair_paid.connect(play.bind("coins").unbind(6))
	game.delivery_paid.connect(play.bind("parcel").unbind(1))
	game.room_item_installed.connect(play.bind("click").unbind(2))

func set_volume(value: int) -> void:
	value = clampi(value, 0, 100)
	if value == volume:
		return
	if volume > 0:
		_last_volume = volume
	volume = value
	for key in _players:
		if volume == 0:
			_players[key].stop()
		else:
			_players[key].volume_db = _level(key)
	_pending_save = true
	_save_timer.start(0.35)

func toggle_mute() -> void:
	set_volume(_last_volume if volume == 0 else 0)

func _save() -> void:
	if not _pending_save:
		return
	var config := ConfigFile.new()
	config.set_value("audio", "volume", volume)
	if config.save(_prefs_path) != OK:
		push_warning("Volume sonore non enregistré.")
	else:
		_pending_save = false

func _exit_tree() -> void:
	_save()

func _level(key: String) -> float:
	return linear_to_db(volume * 0.01) + float(GAIN_DB[key])

func play(key: String) -> void:
	var now := Time.get_ticks_msec()
	if volume <= 0 or now < int(_next_play.get(key, 0)) or not is_inside_tree():
		return
	var player: AudioStreamPlayer = _players[key]
	_next_play[key] = now + int(COOLDOWN_MS[key])
	player.volume_db = _level(key)
	player.play()
