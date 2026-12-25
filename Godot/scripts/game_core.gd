extends Node
## Socle partagé de TycoonGame : signaux, constantes, état de la partie,
## initialisation, formatage et petites fabriques de contenu.

signal state_changed
signal customer_added(customer: Dictionary)
signal customer_removed(customer: Dictionary, reason: String)
signal repair_paid(bench_id: String, payout: float, rep: float, xp: int, customer_name: String, device_name: String)
signal delivery_paid(amount: float)
signal room_updated(room_id: String)
signal room_item_installed(room_id: String, item_id: String)
signal bench_added(bench_id: String)
signal bench_updated(bench_id: String)
signal cash_desk_updated(level: int)
signal shop_updated(level: int)
signal game_reset
signal toast_requested(text: String, kind: String)
signal toast_card_requested(title: String, text: String, tag: String, kind: String)
signal offline_report(text: String)
signal save_recovery_required(kind: String, preserved_path: String)
signal grid_debug_toggled(enabled: bool)

## Chemin de sauvegarde (surchargeable par les tests pour ne jamais toucher la vraie partie).
static var save_path: String = "user://savegame.json"
const SAVE_VERSION := 3
const FREE_AGENT := GameContent.FREE_AGENT
const WEATHER_CLEAR := GameContent.WEATHER_CLEAR
const WEATHER_RAIN := GameContent.WEATHER_RAIN
const WEATHER_FOG := GameContent.WEATHER_FOG
const WEATHER_STORM := GameContent.WEATHER_STORM

const SALARY_INTERVAL := TycoonEconomy.SALARY_INTERVAL
# Réputation et progression : constantes centralisées dans TycoonEconomy.
const MAX_REPUTATION := TycoonEconomy.MAX_REPUTATION
const MAX_SEGMENT_BUDGET := TycoonEconomy.MAX_SEGMENT_BUDGET
const MAX_SEGMENT_REP_MULT := TycoonEconomy.MAX_SEGMENT_REP_MULT
# Niveau du joueur : 100 XP par niveau, 8 niveaux, +2 % de vitesse par niveau (max +14 %).
const XP_PER_LEVEL := TycoonEconomy.XP_PER_LEVEL
const PLAYER_LEVEL_SPEED_STEP := TycoonEconomy.PLAYER_LEVEL_SPEED_STEP
const PLAYER_LEVEL_SPEED_MAX := TycoonEconomy.PLAYER_LEVEL_SPEED_STEP * float(TycoonEconomy.PLAYER_LEVEL_MAX - 1)
const PLAYER_LEVEL_MAX := TycoonEconomy.PLAYER_LEVEL_MAX
const XP_FOR_MAX_LEVEL := TycoonEconomy.XP_FOR_MAX_LEVEL
# Qualité : part globale bornée et part employé bornée.
const MAX_GLOBAL_QUALITY_BONUS := 0.70
const EMP_QUALITY_BONUS_PER_POINT := 0.20
const EMP_QUALITY_MIN_BONUS := -0.20
const EMP_QUALITY_MAX_BONUS := 0.25
# Cadence de demande : intervalles et délai minimal évoluent avec la réputation ou la boutique.
const BASE_SPAWN_INTERVAL := 12.0
const MIN_SPAWN_INTERVAL := 8.0
const BASE_ARRIVAL_GAP := 4.0
const MIN_ARRIVAL_GAP := 2.0
const BASE_INTAKE_DURATION := 6.0
const BASE_CHECKOUT_DURATION := 4.0
const BASE_PHONE_INTERVAL := 45.0
const MIN_PHONE_INTERVAL := 18.0
const MAX_SEATS := 12
const QUEUE_SPOTS := 6
# Cadeau quotidien : argent et réputation uniquement.
const DAY_SECONDS := 86400.0 # Le cadeau quotidien reste lié au calendrier réel.
const SHOP_DAY_SECONDS := 1200.0
const SHOP_OPENING_TIME := SHOP_DAY_SECONDS / 3.0 # Début de partie à 8 h.
const DAILY_REWARDS: Array = [
	{"money": 120.0, "rep": 10.0},
	{"money": 180.0, "rep": 10.0},
	{"money": 260.0, "rep": 20.0},
	{"money": 360.0, "rep": 20.0},
	{"money": 520.0, "rep": 30.0},
	{"money": 750.0, "rep": 40.0},
	{"money": 1200.0, "rep": 60.0},
]

var c: Dictionary = {}
var rng := RandomNumberGenerator.new()

# Statistiques du joueur
var money: float = 750.0
var reputation: float = 10.0
var level: int = 1
var xp: int = 0
var clients_served: int = 0
var repairs_completed: int = 0
var shop_level_index: int = 0
var cash_desk_level: int = 0

# Progression
var purchased_ids: Dictionary = {}
var completed_trainings: Dictionary = {}
var unlocked_rooms: Dictionary = {}
var room_items: Dictionary = {}
## Anciens objets placés sur la grille (compatibilité sauvegardes) : {uid, building_id, cell_x, cell_z, rotation}.
var placed_objects: Array = []
## Overlay de debug de la grille logique (non sauvegardé, masqué au démarrage).
var grid_debug_visible: bool = false
var bench_levels: Dictionary = {}
var bench_staff: Dictionary = {}
var bench_jobs: Dictionary = {}
var bench_completed: Dictionary = {}
var contracts_active: Dictionary = {}
var contracts_completed: Dictionary = {}
var daily_last_day: int = -1
var daily_streak: int = 0
var shop_seconds := SHOP_OPENING_TIME
var auto_light := true
var tutorial_done := false
# Encaissements de la dernière minute de simulation, hors bonus ponctuels.
var _recent_repairs: Array[Vector2] = []
# Revenu net du jour calendaire conservé pour les sauvegardes existantes.
var day_income: float = 0.0
var day_income_day: int = -1
var delivery_level: int = 0
var delivery_elapsed: float = 0.0

# Employés et clients
var employees: Array = []
var customers: Array = []
var intakes: Array = []
var checkouts: Array = []

# Opérations de l'atelier
var ops: Dictionary = {}

# Environnement
var time_of_day: String = "day"
var weather: String = GameContent.WEATHER_CLEAR
var time_multiplier: float = 1.0

# Monde 3D : si actif, les déplacements physiques conditionnent les timers.
var world_attached: bool = false
var worker_at_counter: Dictionary = {}
var customer_at_counter: Dictionary = {}
var bench_present: Dictionary = {}

# Timers internes
var spawn_timer: float = 2.5
var arrival_cooldown: float = 0.0
var salary_timer: float = 0.0
var phone_timer: float = 22.0
var customer_counter: int = 0
var job_counter: int = 0
var _loaded_with_changes: bool = false
var _pending_offline_text: String = ""
var last_offline_summary: Dictionary = {}

func _init() -> void:
	rng.randomize()

func setup(p_seed: int = -1) -> void:
	c = GameContent.build_content()
	if p_seed >= 0:
		rng.seed = p_seed
	else:
		rng.randomize()
	_init_fresh_state()

func _default_ops() -> Dictionary:
	return {
		"satisfaction": 0.72,
		"reviews_received": 0,
		"review_history": [],
		"pending_warranty": 0,
		"warranty_timer": 0.0,
	}

func _init_fresh_state() -> void:
	money = 750.0
	reputation = 10.0
	level = 1
	xp = 0
	clients_served = 0
	repairs_completed = 0
	shop_level_index = 0
	cash_desk_level = 0
	purchased_ids = {}
	completed_trainings = {}
	# L'Accueil est la pièce construite de base ; l'Atelier se construit ensuite.
	unlocked_rooms = {"reception": true}
	room_items = {"reception": {}}
	placed_objects = []
	bench_levels = {"bench_1": 0}
	bench_staff = {"bench_1": FREE_AGENT}
	bench_jobs = {"bench_1": null}
	bench_completed = {"bench_1": null}
	contracts_active = {}
	contracts_completed = {}
	daily_last_day = -1
	daily_streak = 0
	shop_seconds = SHOP_OPENING_TIME
	auto_light = true
	tutorial_done = false
	_recent_repairs.clear()
	day_income = 0.0
	day_income_day = _today_number()
	delivery_level = 0
	delivery_elapsed = 0.0
	last_offline_summary = {}
	employees = []
	customers = []
	intakes = []
	checkouts = []
	ops = _default_ops()
	time_of_day = "day"
	weather = GameContent.WEATHER_CLEAR
	time_multiplier = 1.0
	spawn_timer = 2.5
	arrival_cooldown = 0.0
	salary_timer = 0.0
	phone_timer = 22.0
	customer_counter = 0
	job_counter = 0
	worker_at_counter = {}
	customer_at_counter = {}
	bench_present = {}

func _toast(text: String, kind: String = "info") -> void:
	toast_requested.emit(text, kind)

func _toast_card(title: String, text: String, tag: String = "", kind: String = "info") -> void:
	## Notification en pastille : titre (métadonnée), message, valeur entre parenthèses (ex. « −12 rép. »), catégorie.
	toast_card_requested.emit(title, text, tag, kind)

func _notify() -> void:
	state_changed.emit()

func fmt_money(v: float) -> String:
	var neg := v < 0.0
	var n := int(round(absf(v)))
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = " " + s.right(3) + out
		s = s.left(s.length() - 3)
	out = s + out
	return ("-" if neg else "") + out + " €"

func fmt_num(v: float, digits: int = 1) -> String:
	return (("%." + str(digits) + "f") % v).replace(".", ",")

func fmt_rep(v: float) -> String:
	return _group_number(fmt_num(v, 1))

func fmt_duration(seconds: float) -> String:
	## Durée lisible : 45 s, 10 min, 13 min 54 s, 1 h 30 min.
	var total := maxi(0, int(ceil(maxf(0.0, seconds))))
	if total < 60:
		return "%d s" % total
	var hours := total / 3600
	var minutes := (total % 3600) / 60
	var secs := total % 60
	if hours > 0:
		return "%d h %02d min" % [hours, minutes] if minutes > 0 else "%d h" % hours
	if secs > 0:
		return "%d min %02d s" % [minutes, secs]
	return "%d min" % minutes

func _has_valid_quality_snapshot(job: Dictionary) -> bool:
	## Vrai si le job porte un facteur qualité fini et strictement positif.
	var q = job.get("quality_mod", null)
	return (typeof(q) == TYPE_FLOAT or typeof(q) == TYPE_INT) and is_finite(float(q)) and float(q) > 0.0

func _group_number(s: String) -> String:
	var neg := s.begins_with("-")
	if neg:
		s = s.substr(1)
	var parts := s.split(",")
	var head := parts[0]
	var out := ""
	while head.length() > 3:
		out = " " + head.right(3) + out
		head = head.left(head.length() - 3)
	var res := head + out
	if parts.size() > 1:
		res += "," + parts[1]
	return ("-" if neg else "") + res

func _plur(n: int, singular: String, plural: String = "") -> String:
	return "%d %s" % [n, singular if n <= 1 else (plural if plural != "" else singular + "s")]

func _find_def(list: Array, id: String) -> Dictionary:
	for d in list:
		if d.get("id", "") == id:
			return d
	return {}

func _base_role(list: Array) -> Dictionary:
	for r in list:
		if str(r.get("promote_from", "")) == "":
			return r
	return {}

func _next_role(list: Array, role_id: String) -> Dictionary:
	for r in list:
		if str(r.get("promote_from", "")) == role_id:
			return r
	return {}

func shop_minutes() -> int:
	return floori(shop_seconds * 1440.0 / SHOP_DAY_SECONDS)

func shop_day() -> int:
	return 1 + floori(shop_seconds / SHOP_DAY_SECONDS)

func _shop_light() -> String:
	var hour := (shop_minutes() % 1440) / 60
	if hour >= 21 or hour < 6:
		return "night"
	return "dusk" if hour >= 18 or hour < 8 else "day"

func _today_number(day_number: int = -1) -> int:
	if day_number >= 0:
		return day_number
	# Jour calendaire local : le jour bascule à minuit local, pas à minuit UTC.
	var date := Time.get_date_dict_from_system()
	var midnight := Time.get_unix_time_from_datetime_dict({
		"year": int(date.get("year", 1970)), "month": int(date.get("month", 1)), "day": int(date.get("day", 1)),
		"hour": 0, "minute": 0, "second": 0,
	})
	return int(floor(float(midnight) / DAY_SECONDS))

func level_from_xp(total_xp: int) -> int:
	return TycoonEconomy.level_from_xp(total_xp)
