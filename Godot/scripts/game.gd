class_name TycoonGame
extends Node
## Cœur de simulation du tycoon : économie, clients, réception, établis,
## employés, pièces, formations, contrats, opérations et sauvegarde.
## Porté depuis les managers Unity (GameManager, CustomerManager, EmployeeManager,
## ProgressionManager, CashierManager, Building, SaveManager, WorkshopOperationsSystem).

signal state_changed
signal customer_added(customer: Dictionary)
signal customer_removed(customer: Dictionary, reason: String)
signal repair_paid(bench_id: String, payout: float, rep: float, xp: int, customer_name: String, device_name: String)
signal staffing_bonus_paid(bench_id: String, money: float, rep: float)
signal level_up(new_level: int)
signal room_updated(room_id: String)
signal bench_added(bench_id: String)
signal bench_updated(bench_id: String)
signal cash_desk_updated(level: int)
signal shop_updated(level: int)
signal game_reset
signal toast_requested(text: String, kind: String)
signal review_added(text: String, rating: float)
signal offline_report(text: String)
signal grid_debug_toggled(enabled: bool)

## Chemin de sauvegarde (surchargeable par les tests pour ne jamais toucher la vraie partie).
static var save_path: String = "user://savegame.json"
const SAVE_VERSION := 2
const FREE_AGENT := "free_agent"
## Modules de pièce : 3 niveaux (installation = niveau 1, puis 2 améliorations).
const ROOM_ITEM_MAX_LEVEL := 3
const ROOM_ITEM_UPGRADE_COST_RATIO := 0.6
const ROOM_ITEM_UPGRADE_BONUS_STEP := 0.5
const WEATHER_RAIN := 1
const WEATHER_FOG := 2
const WEATHER_STORM := 4

const SALARY_INTERVAL := 60.0
# daily_wage (employés) = montant prélevé à chaque SALARY_INTERVAL (60 s) ; l'interface l'affiche par minute.
# Réputation bornée, qualité plafonnée sur la note et le gain de réputation, segments compressés.
const MAX_REPUTATION := 2000.0
const QUALITY_FACTOR_MIN := 0.7
const QUALITY_FACTOR_MAX := 2.0
const QUALITY_REP_MIN := 0.8
const QUALITY_REP_MAX := 1.25
const RATING_BASE := 2.0
const RATING_QUALITY_WEIGHT := 1.0
const RATING_PATIENCE_WEIGHT := 2.0
const MAX_SEGMENT_BUDGET := 2.0
const MAX_SEGMENT_REP_MULT := 1.5
# Staffing par zone (mode Refondation) : seuil critique sous 50 % de la demande (comme PET).
const STAFF_CRITICAL_FACTOR := 0.5
const STAFF_OWNER_TECHNICIANS := 1
# Niveau du joueur : 100 XP par niveau, +2 % de vitesse de réparation par niveau, plafond +30 % au niveau 16.
const XP_PER_LEVEL := 100
const PLAYER_LEVEL_SPEED_STEP := 0.02
const PLAYER_LEVEL_SPEED_MAX := 0.30
const PLAYER_LEVEL_MAX := 16
const XP_FOR_MAX_LEVEL := XP_PER_LEVEL * (PLAYER_LEVEL_MAX - 1)
# Budget qualité : qmod = 1 + part globale (0..0,70, croissante sans pallier nul) + part employé (-0,20..+0,25) + part palier (0..+0,30).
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
const OFFLINE_MIN_SECONDS := 30.0
const OFFLINE_CAP_SECONDS := 14400.0
const MAX_SEATS := 12
const QUEUE_SPOTS := 6
const OBJECTIVE_DURATION := 300.0
const OBJECTIVE_REWARD_MONEY := 150.0
const OBJECTIVE_REWARD_REP := 20.0
const LOCAL_MISSION_TYPES := ["repairs", "category", "min_rating", "no_warranty_streak", "equipment"]
# Contrôles qualité (inspiration des Ordres de Prison Empire Tycoon)
const MARKET_EVENT_INTERVAL := 240.0
const MARKET_EVENT_DURATION := 120.0
# Commandes express (inspiration Lumber Inc : emplacements + recharge + superviseur)
const EXPRESS_SLOT_COUNT := 2
const EXPRESS_SUPERVISOR_COST := 5000.0
const EXPRESS_SUPERVISOR_BONUS := 0.10
const EXPRESS_ORDER_TIME := 150.0
const EXPRESS_COOLDOWN := 35.0
const EXPRESS_MIN_REQUIRED := 3
const EXPRESS_MAX_REQUIRED := 10
# Cadeau quotidien et boost (inspiration tycoons idle : récompense de connexion, coup de pouce)
const DAY_SECONDS := 86400.0
const DAILY_REWARDS: Array = [
	{"money": 120.0, "rep": 10.0},
	{"money": 180.0, "rep": 10.0},
	{"money": 260.0, "rep": 20.0},
	{"money": 360.0, "rep": 20.0},
	{"money": 520.0, "rep": 30.0},
	{"money": 750.0, "rep": 40.0},
	{"money": 1200.0, "rep": 60.0},
]
const BOOST_DURATION := 60.0
const BOOST_COOLDOWN := 180.0
const BOOST_MULT := 2.0

var c: Dictionary = {}
var rng := RandomNumberGenerator.new()

# Statistiques du joueur
var money: float = 750.0
var reputation: float = 10.0
var level: int = 1
var xp: int = 0
var workshops_count: int = 1
var employees_count: int = 0
var clients_served: int = 0
var repairs_completed: int = 0
var shop_level_index: int = 0
var cash_desk_level: int = 0

# Progression
var purchased_ids: Dictionary = {}
var completed_trainings: Dictionary = {}
var unlocked_rooms: Dictionary = {}
var room_items: Dictionary = {}
## Niveaux des modules installés : {room_id: {item_id: 1..ROOM_ITEM_MAX_LEVEL}} (absent = niveau 1).
var room_item_levels: Dictionary = {}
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
var express_slots: Array = []
var express_auto: bool = false
var daily_last_day: int = -1
var daily_streak: int = 0
var parts_policy: String = "standard"
var repair_pass: Dictionary = {}
var boost_remaining: float = 0.0
var boost_cooldown: float = 0.0
# Revenu net du jour calendaire (gains − achats et salaires), affiché dans la barre du haut.
var day_income: float = 0.0
var day_income_day: int = -1
var _reno_progress_cache_key: String = ""
var _reno_progress_cache: Dictionary = {}

# Employés et clients
var employees: Array = []
var customers: Array = []
var intakes: Array = []
var checkouts: Array = []

# Opérations de l'atelier
var ops: Dictionary = {}

# Environnement
var time_of_day: String = "day"
var weather_mask: int = 0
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
		"quality_score": 0.7,
		"average_rating": 0.0,
		"reviews_received": 0,
		"last_review_rating": "",
		"last_review_text": "",
		"review_history": [],
		"successful_repairs": 0,
		"warranty_claims": 0,
		"pending_warranty": 0,
		"warranty_timer": 0.0,
		"objective_progress": 0,
		"objective_target": 5,
		"objective_cycle": 0,
		"objective_remaining": OBJECTIVE_DURATION,
		"mission_current": {},
		"mission_deck": [],
		"mission_successes": 0,
		"mission_total": 0,
		"mission_bonus_count": 0,
		"mission_last": {},
		"quality_control": _default_quality_control_state(),
		"quality_labels": [],
		"active_market_event": "",
		"active_event_category": "",
		"market_event_remaining": 0.0,
		"event_timer": 0.0,
		"word_of_mouth_count": 0,
		"word_of_mouth_remaining": 0.0,
		"offline": {"repairs": 0, "clients": 0, "money": 0.0, "reputation": 0.0, "contracts": 0, "xp": 0, "elapsed": 0.0, "staffed_benches": 0, "pass_points": 0},
	}

func _init_fresh_state() -> void:
	money = 750.0
	reputation = 10.0
	level = 1
	xp = 0
	workshops_count = 1
	employees_count = 0
	clients_served = 0
	repairs_completed = 0
	shop_level_index = 0
	cash_desk_level = 0
	purchased_ids = {}
	completed_trainings = {}
	unlocked_rooms = {"main_workshop": true}
	room_items = {"main_workshop": {"workbench": true}}
	room_item_levels = {}
	placed_objects = []
	bench_levels = {"bench_1": 0}
	bench_staff = {"bench_1": FREE_AGENT}
	bench_jobs = {"bench_1": null}
	bench_completed = {"bench_1": null}
	contracts_active = {}
	contracts_completed = {}
	express_auto = false
	express_slots = [_new_express_order(), _express_waiting_slot()]
	daily_last_day = -1
	daily_streak = 0
	parts_policy = parts_policy_default()
	repair_pass = _default_repair_pass()
	boost_remaining = 0.0
	boost_cooldown = 0.0
	day_income = 0.0
	day_income_day = _today_number()
	last_offline_summary = {}
	employees = []
	customers = []
	intakes = []
	checkouts = []
	ops = _default_ops()
	_setup_fresh_missions()
	time_of_day = "day"
	weather_mask = 0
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

func start_fresh(delete_save: bool = false) -> void:
	if c.is_empty():
		c = GameContent.build_content()
	if delete_save:
		delete_save_files()
	_init_fresh_state()
	rng.randomize()
	game_reset.emit()
	state_changed.emit()
	_toast("Nouvelle partie : votre atelier est prêt.", "info")

# ───────────────────────────── Utilitaires & notifications ─────────────────────────────

func _toast(text: String, kind: String = "info") -> void:
	toast_requested.emit(text, kind)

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

func _price(v: float) -> String:
	return "Gratuit" if v <= 0.0 else fmt_money(v)

func fmt_num(v: float, digits: int = 1) -> String:
	return (("%." + str(digits) + "f") % v).replace(".", ",")

func fmt_rep(v: float) -> String:
	return _group_number(fmt_num(v, 1))

func _group_number(s: String) -> String:
	var neg := s.begins_with("-")
	if neg:
		s = s.substr(1)
	var parts := s.split(".")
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

# ───────────────────────────── Accès boutique / plafonds ─────────────────────────────

func current_shop() -> Dictionary:
	return c.shop_levels[clampi(shop_level_index, 0, c.shop_levels.size() - 1)]

func next_shop() -> Dictionary:
	if shop_level_index + 1 < c.shop_levels.size():
		return c.shop_levels[shop_level_index + 1]
	return {}

func max_benches() -> int:
	return int(current_shop().max_benches)

func max_technicians() -> int:
	return int(current_shop().max_techs)

func cash_desk() -> Dictionary:
	return c.cash_desk_levels[clampi(cash_desk_level, 0, c.cash_desk_levels.size() - 1)]

func next_cash_desk() -> Dictionary:
	if cash_desk_level + 1 < c.cash_desk_levels.size():
		return c.cash_desk_levels[cash_desk_level + 1]
	return {}

func max_cashiers() -> int:
	return min(int(current_shop().max_cashiers), int(cash_desk().max_cashiers))

func phone_bonus() -> float:
	## Meilleur bonus téléphone entre la caisse et les caissiers embauchés.
	var bonus := float(cash_desk().phone_bonus)
	for emp in cashier_employees():
		var role := _role_for_employee(emp)
		bonus = maxf(bonus, float(role.get("phone_bonus", 0.0)))
	return bonus

func room_def(room_id: String) -> Dictionary:
	return _find_def(c.rooms, room_id)

func device_by_id(id: String) -> Dictionary:
	return _find_def(c.devices, id)

func contract_by_id(id: String) -> Dictionary:
	return _find_def(c.contracts, id)

func room_name(room_id: String) -> String:
	var d := room_def(room_id)
	return d.get("name", room_id)

func _name_for_id(id: String) -> String:
	for key in ["trainings", "tools", "machines", "research"]:
		for d in c[key]:
			if d.id == id:
				return d.name
	return id

# ───────────────────────────── Bonus dérivés ─────────────────────────────

func _prereqs_met(reqs: Array) -> bool:
	for req in reqs:
		if not purchased_ids.has(req):
			return false
	return true

func _prereq_names(reqs: Array) -> String:
	var names: Array = []
	for req in reqs:
		names.append(_name_for_id(req))
	return ", ".join(names)

func _room_bonus(stat: String) -> float:
	var total := 0.0
	for room_id in room_items.keys():
		var items: Dictionary = room_items[room_id]
		for item_id in items.keys():
			var bonuses: Dictionary = c.room_bonuses.get(item_id, {})
			if bonuses.has(stat):
				var lvl := room_item_level(str(room_id), str(item_id))
				total += float(bonuses[stat]) * room_item_bonus_multiplier(maxi(1, lvl))
	return total

func total_satisfaction_bonus() -> float:
	return _room_bonus("satisfaction") + renovation_bonus("satisfaction")

func total_patience_bonus() -> float:
	return _room_bonus("patience") + renovation_bonus("patience")

func total_speed_bonus() -> float:
	var b := 0.0
	for t in c.trainings:
		if completed_trainings.has(t.id):
			b += float(t.speed)
	for key in ["tools", "machines", "research"]:
		for d in c[key]:
			if purchased_ids.has(d.id):
				b += float(d.speed)
	b += _room_bonus("speed") + renovation_bonus("speed")
	return b

func total_quality_bonus() -> float:
	var b := 0.0
	for t in c.trainings:
		if completed_trainings.has(t.id):
			b += float(t.quality)
	for key in ["tools", "machines", "research"]:
		for d in c[key]:
			if purchased_ids.has(d.id):
				b += float(d.quality)
	b += _room_bonus("quality")
	return b

func repair_speed_multiplier(bench_id: String) -> float:
	## Vitesse de l'établi : bonus globaux additifs, puis opérateur, palier et niveau du joueur en multiplicateurs.
	var emp := bench_operator(bench_id)
	var tier := bench_tier(bench_id)
	var emp_speed := float(emp.get("speed", 1.0)) if not emp.is_empty() else 1.0
	return maxf(0.1, (1.0 + total_speed_bonus()) * emp_speed * float(tier.speed) * (1.0 + player_level_speed_bonus()))

func global_quality_bonus(raw_bonus: float = -1.0) -> float:
	## Apport qualité des formations/outils/machines/recherche/pièces : croissant sans pallier nul, borné.
	var raw := maxf(0.0, total_quality_bonus() if raw_bonus < 0.0 else raw_bonus)
	return MAX_GLOBAL_QUALITY_BONUS * raw / (raw + MAX_GLOBAL_QUALITY_BONUS)

func employee_quality_bonus(emp_quality: float) -> float:
	return clampf((emp_quality - 1.0) * EMP_QUALITY_BONUS_PER_POINT, EMP_QUALITY_MIN_BONUS, EMP_QUALITY_MAX_BONUS)

func repair_quality_modifier(bench_id: String) -> float:
	## Qualité de l'établi : parts additives global (bornée), employé (bornée), palier (0..+0,30)
	## et politique qualité des pièces (Économique -0,08 / Standard 0 / Premium +0,12).
	var emp := bench_operator(bench_id)
	var tier := bench_tier(bench_id)
	var emp_quality := float(emp.get("quality", 1.0)) if not emp.is_empty() else 1.0
	var qmod := 1.0 + global_quality_bonus() + employee_quality_bonus(emp_quality) + (float(tier.quality) - 1.0) + parts_policy_quality_delta()
	return maxf(0.1, qmod)

func active_seats() -> int:
	return clampi(int(current_shop().seats) + int(round(_room_bonus("seats"))), 1, MAX_SEATS)

func is_category_unlocked(cat: String) -> bool:
	if c.base_categories.has(cat):
		return true
	for t in c.trainings:
		if completed_trainings.has(t.id) and str(t.get("category", "")) == cat:
			return true
	for key in ["machines", "research"]:
		for d in c[key]:
			if purchased_ids.has(d.id) and d.get("unlock_categories", []).has(cat):
				return true
	return false

func is_device_unlocked(device: Dictionary) -> bool:
	if is_category_unlocked(device.category):
		return true
	for t in c.trainings:
		if completed_trainings.has(t.id) and t.get("devices", []).has(device.id):
			return true
	return false

func demand_multiplier() -> float:
	var event_mult := 1.35 if str(ops.active_market_event) != "" else 1.0
	var wom_mult: float = 1.0 + minf(0.45, float(int(ops.word_of_mouth_count)) * 0.08)
	return event_mult * wom_mult

func market_event_label() -> String:
	match str(ops.active_market_event):
		"event_smartphone_rush": return "Rush smartphones"
		"event_console_tournament": return "Tournoi console"
		"event_back_to_school": return "Retour à l'école (tablettes)"
		"event_business_refresh": return "Renouvellement entreprises (PC)"
		_: return ""

# ───────────────────────────── Employés ─────────────────────────────

func hire_technician(role_id: String) -> bool:
	var role := _find_def(c.tech_roles, role_id)
	if role.is_empty() or str(role.promote_from) != "":
		_toast("Ce rôle ne peut pas être embauché directement.", "warning")
		return false
	if hired_tech_count() >= max_technicians():
		_toast("Limite de techniciens atteinte pour ce niveau de boutique.", "warning")
		return false
	if hired_tech_count() >= bench_levels.size():
		_toast("Aucun établi libre : achetez ou débloquez un établi.", "warning")
		return false
	if money < float(role.hiring_cost):
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-float(role.hiring_cost))
	var emp := _create_employee(role, "technician")
	employees.append(emp)
	employees_count = employees.size()
	ensure_all_techs_assigned()
	_notify()
	_toast("%s embauché(e) !" % role.name, "success")
	return true

func hire_cashier(role_id: String) -> bool:
	var role := _find_def(c.cashier_roles, role_id)
	if role.is_empty() or str(role.promote_from) != "":
		_toast("Ce rôle ne peut pas être embauché directement.", "warning")
		return false
	if hired_cashier_count() >= max_cashiers():
		_toast("Capacité d'accueil atteinte (caisse ou boutique).", "warning")
		return false
	if money < float(role.hiring_cost):
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-float(role.hiring_cost))
	var emp := _create_employee(role, "cashier")
	employees.append(emp)
	employees_count = employees.size()
	ensure_all_techs_assigned()
	_notify()
	_toast("%s embauché(e) !" % role.name, "success")
	return true

func _create_employee(role: Dictionary, role_type: String) -> Dictionary:
	var n := 1
	var new_id := ""
	while true:
		new_id = "%s_%d" % [role.id, n]
		if employee_by_id(new_id).is_empty() and not bench_staff.values().has(new_id):
			break
		n += 1
	var is_tech := role_type == "technician"
	return {
		"id": new_id,
		"role_id": str(role.id),
		"role_type": role_type,
		"name": str(role.name),
		"level": 1,
		"daily_wage": float(role.wage),
		"speed": float(role.speed) if is_tech else float(role.intake_speed),
		"quality": float(role.quality) if is_tech else 1.0,
		"spec": str(role.get("spec", "Smartphone")),
		"assigned_bench": "",
	}

func _free_agent_employee() -> Dictionary:
	return {"id": FREE_AGENT, "role_id": "", "role_type": "technician", "name": "Vous", "level": 1, "daily_wage": 0.0, "speed": 1.0, "quality": 1.0, "spec": "Smartphone", "assigned_bench": "bench_1"}

func employee_by_id(id: String) -> Dictionary:
	for emp in employees:
		if emp.get("id", "") == id:
			return emp
	if id == FREE_AGENT:
		return _free_agent_employee()
	return {}

func hired_tech_count() -> int:
	var n := 0
	for emp in employees:
		if emp.get("role_type", "technician") == "technician":
			n += 1
	return n

func hired_cashier_count() -> int:
	var n := 0
	for emp in employees:
		if emp.get("role_type", "technician") == "cashier":
			n += 1
	return n

func tech_employees() -> Array:
	var out: Array = []
	for emp in employees:
		if emp.get("role_type", "technician") == "technician":
			out.append(emp)
	return out

func cashier_employees() -> Array:
	var out: Array = []
	for emp in employees:
		if emp.get("role_type", "technician") == "cashier":
			out.append(emp)
	return out

# ───────────────────────────── Staffing par zone (mode Refondation) ─────────────────────────────
# Chaque pièce débloquée demande des employés (workers_required / workers_type_required).
# La demande est mutualisée par type ; la couverture = fournis / demandés (0..1).
# Chaque zone porte un besoin (need_name) dont la récompense (argent, réputation) est
# multipliée par la couverture du type. Le gérant gratuit compte comme 1 technicien.

func room_staff_def(room_id: String) -> Dictionary:
	return c.get("room_staffing", {}).get(room_id, {})

func staff_type_name(worker_type: String) -> String:
	return "caissier" if worker_type == "cashier" else "technicien"

func staff_type_label(worker_type: String) -> String:
	return "Caissiers" if worker_type == "cashier" else "Techniciens"

func staff_need_text(required: int, worker_type: String) -> String:
	return _plur(maxi(0, required), staff_type_name(worker_type))

func staff_supplied(worker_type: String) -> int:
	if worker_type == "cashier":
		return hired_cashier_count()
	if worker_type == "technician":
		return hired_tech_count() + STAFF_OWNER_TECHNICIANS
	return 0

func staff_required(worker_type: String) -> int:
	var total := 0
	for room_id in unlocked_rooms.keys():
		var def := room_staff_def(str(room_id))
		if def.is_empty():
			continue
		if str(def.get("workers_type_required", "technician")) == worker_type:
			total += maxi(0, int(def.get("workers_required", 0)))
	return total

func staff_coverage_factor(worker_type: String) -> float:
	var required := staff_required(worker_type)
	if required <= 0:
		return 1.0
	return clampf(float(staff_supplied(worker_type)) / float(required), 0.0, 1.0)

func staffing_state(hired: int, required: int) -> String:
	## Seuils PET Refondation : complet à 100 %, critique sous 50 % (CRITICAL_STAFF_FACTOR).
	if required <= 0:
		return "none"
	if hired >= required:
		return "complete"
	if float(hired) < float(required) * STAFF_CRITICAL_FACTOR:
		return "critical"
	return "short"

func staffing_state_label(state: String) -> String:
	match state:
		"complete":
			return "Complet"
		"short":
			return "Partiel"
		"critical":
			return "Critique"
		"locked":
			return "Verrouillé"
		_:
			return "Aucun besoin"

func staffing_room_entry(room_id: String) -> Dictionary:
	var def := room_staff_def(room_id)
	if def.is_empty():
		return {}
	var worker_type := str(def.get("workers_type_required", "technician"))
	var unlocked: bool = unlocked_rooms.has(room_id)
	var zone_required := maxi(0, int(def.get("workers_required", 0)))
	var required := staff_required(worker_type) if unlocked else zone_required
	var supplied := staff_supplied(worker_type)
	var factor := 0.0
	var state := "locked"
	if unlocked:
		factor = staff_coverage_factor(worker_type)
		state = staffing_state(supplied, required)
	var base_money := float(def.get("reward_money", 0.0))
	var base_rep := float(def.get("reward_rep", 0.0))
	return {
		"room_id": room_id,
		"room_name": room_name(room_id),
		"need_id": str(def.get("need_id", "")),
		"need_name": str(def.get("need_name", "")),
		"need_desc": str(def.get("need_desc", "")),
		"worker_type": worker_type,
		"worker_label": staff_type_name(worker_type),
		"worker_label_plural": staff_type_label(worker_type),
		"workers_required": zone_required,
		"total_required": required,
		"hired": supplied,
		"owner_included": STAFF_OWNER_TECHNICIANS if worker_type == "technician" and unlocked else 0,
		"factor": factor,
		"percent": int(round(factor * 100.0)),
		"state": state,
		"state_label": staffing_state_label(state),
		"unlocked": unlocked,
		"reward_money": base_money,
		"reward_rep": base_rep,
		"current_money": base_money * factor,
		"current_rep": base_rep * factor,
	}

func staff_type_summary(worker_type: String) -> Dictionary:
	var supplied := staff_supplied(worker_type)
	var required := staff_required(worker_type)
	var factor := staff_coverage_factor(worker_type)
	var state := staffing_state(supplied, required)
	var zones: Array = []
	var uncovered: Array = []
	var full_money := 0.0
	var full_rep := 0.0
	for room in c.rooms:
		var rid := str(room.id)
		if not unlocked_rooms.has(rid):
			continue
		var def := room_staff_def(rid)
		if def.is_empty() or str(def.get("workers_type_required", "technician")) != worker_type:
			continue
		zones.append(rid)
		full_money += float(def.get("reward_money", 0.0))
		full_rep += float(def.get("reward_rep", 0.0))
		var entry := staffing_room_entry(rid)
		if str(entry.get("state", "")) != "complete":
			uncovered.append(entry)
	return {
		"worker_type": worker_type,
		"label": staff_type_label(worker_type),
		"singular": staff_type_name(worker_type),
		"hired": supplied,
		"required": required,
		"missing": maxi(0, required - supplied),
		"factor": factor,
		"percent": int(round(factor * 100.0)),
		"state": state,
		"state_label": staffing_state_label(state),
		"owner_included": STAFF_OWNER_TECHNICIANS if worker_type == "technician" else 0,
		"zones": zones,
		"uncovered": uncovered,
		"needs_total": zones.size(),
		"needs_covered": zones.size() - uncovered.size(),
		"full_money": full_money,
		"full_rep": full_rep,
		"current_money": full_money * factor,
		"current_rep": full_rep * factor,
	}

func staffing_need_rewards() -> Dictionary:
	## Somme des récompenses de besoins des pièces débloquées, pondérée par la couverture
	## du type d'employé (0..1). Une zone sous-staffée rapporte moins, jamais zéro.
	var money_reward := 0.0
	var rep_reward := 0.0
	var needs_total := 0
	var complete := 0
	var short_count := 0
	var critical := 0
	var required_by_type := {"technician": staff_required("technician"), "cashier": staff_required("cashier")}
	var supplied_by_type := {"technician": staff_supplied("technician"), "cashier": staff_supplied("cashier")}
	var factor_by_type := {
		"technician": clampf(float(supplied_by_type.technician) / float(maxi(1, int(required_by_type.technician))), 0.0, 1.0) if int(required_by_type.technician) > 0 else 1.0,
		"cashier": clampf(float(supplied_by_type.cashier) / float(maxi(1, int(required_by_type.cashier))), 0.0, 1.0) if int(required_by_type.cashier) > 0 else 1.0,
	}
	for room in c.rooms:
		var rid := str(room.id)
		if not unlocked_rooms.has(rid):
			continue
		var def := room_staff_def(rid)
		if def.is_empty():
			continue
		var worker_type := str(def.get("workers_type_required", "technician"))
		var factor: float = factor_by_type.get(worker_type, 0.0)
		money_reward += float(def.get("reward_money", 0.0)) * factor
		rep_reward += float(def.get("reward_rep", 0.0)) * factor
		needs_total += 1
		match staffing_state(int(supplied_by_type.get(worker_type, 0)), int(required_by_type.get(worker_type, 0))):
			"complete":
				complete += 1
			"short":
				short_count += 1
			"critical":
				critical += 1
	return {
		"money": money_reward,
		"rep": rep_reward,
		"needs_total": needs_total,
		"complete": complete,
		"short": short_count,
		"critical": critical,
	}

func staffing_overview() -> Dictionary:
	var tech := staff_type_summary("technician")
	var cash := staff_type_summary("cashier")
	return {"technician": tech, "cashier": cash, "types": [tech, cash], "rewards": staffing_need_rewards()}

func staffing_room_signature(room_id: String) -> String:
	## Signature stable de la couverture d'une zone (utilisée par les tests et l'onglet EMPLOYÉS ;
	## le panneau de pièce n'affiche plus la carte personnel).
	var entry := staffing_room_entry(room_id)
	if entry.is_empty():
		return "none"
	return "%s|%d|%d|%d|%d|%s" % [str(entry.get("worker_type", "")), int(entry.get("hired", 0)), int(entry.get("total_required", 0)), int(entry.get("workers_required", 0)), int(entry.get("percent", 0)), str(entry.get("state", ""))]

# ───────────────────────────── Besoins des clients en attente ─────────────────────────────
# Dès que l'Accueil est ouvert, chaque client en attente exprime un besoin parmi
# `reception_needs` (content.gd). Un équipement d'Accueil installé satisfait le
# besoin correspondant : patience préservée et satisfaction en hausse ; sinon la
# patience s'écoule plus vite et la satisfaction baisse. Sans Accueil ouvert, les
# formules existantes restent inchangées.

func reception_needs() -> Array:
	return c.get("reception_needs", {}).get("needs", [])

func reception_need_rules() -> Dictionary:
	return c.get("reception_needs", {}).get("rules", {})

func reception_need_rules_text() -> String:
	var rules := reception_need_rules()
	var bonus_pct := int(round(float(rules.get("satisfaction_bonus", 0.08)) * 100.0))
	var penalty_pct := int(round(float(rules.get("satisfaction_penalty", 0.05)) * 100.0))
	return "Satisfait : patience ×%s · satisfaction +%d %% — non satisfait : patience ×%s · satisfaction −%d %%" % [
		fmt_num(float(rules.get("patience_mult_satisfied", 0.75)), 2), bonus_pct,
		fmt_num(float(rules.get("patience_mult_unmet", 1.15)), 2), penalty_pct,
	]

func reception_need_def(need_id: String) -> Dictionary:
	for need in reception_needs():
		if str(need.get("id", "")) == need_id:
			return need
	return {}

func _default_reception_need_id(customer_id: String = "") -> String:
	var needs := reception_needs()
	if needs.is_empty():
		return ""
	if customer_id != "":
		return str(needs[posmod(customer_id.hash(), needs.size())].get("id", ""))
	return str(needs[0].get("id", ""))

func customer_need_id(cust: Dictionary) -> String:
	var need_id := str(cust.get("need_id", ""))
	if not reception_need_def(need_id).is_empty():
		return need_id
	return _default_reception_need_id(str(cust.get("id", "")))

func customer_need_def(cust: Dictionary) -> Dictionary:
	return reception_need_def(customer_need_id(cust))

func reception_needs_active() -> bool:
	return unlocked_rooms.has("reception") and not reception_needs().is_empty()

func reception_need_equipment_owned(need_id: String) -> bool:
	var need := reception_need_def(need_id)
	if need.is_empty():
		return false
	var equipment := str(need.get("equipment", ""))
	return equipment != "" and is_room_item_purchased("reception", equipment)

func customer_need_satisfied(cust: Dictionary) -> bool:
	return reception_need_equipment_owned(customer_need_id(cust))

func customer_need_patience_mult(cust: Dictionary) -> float:
	if not reception_needs_active():
		return 1.0
	var rules := reception_need_rules()
	if customer_need_satisfied(cust):
		return float(rules.get("patience_mult_satisfied", 0.75))
	return float(rules.get("patience_mult_unmet", 1.15))

func customer_waiting_satisfaction(cust: Dictionary) -> float:
	## Satisfaction recalculée pendant l'attente depuis la patience restante.
	var ratio := clampf(float(cust.get("patience", 0.0)) / maxf(1.0, float(cust.get("max_patience", 60.0))), 0.0, 1.0)
	if not reception_needs_active():
		return ratio
	var rules := reception_need_rules()
	if customer_need_satisfied(cust):
		return clampf(ratio + float(rules.get("satisfaction_bonus", 0.08)), 0.0, 1.0)
	return clampf(ratio - float(rules.get("satisfaction_penalty", 0.05)), 0.0, 1.0)

func _customer_in_service(cust: Dictionary) -> bool:
	var cid := str(cust.get("id", ""))
	return is_customer_in_repair(cid) or bool(cust.get("is_in_intake", false)) or bool(cust.get("checkout_pending", false)) or _has_intake_for(cid) or _has_checkout_for(cid)

func customer_is_waiting(cust: Dictionary) -> bool:
	return bool(cust.get("arrived", false)) and not _customer_in_service(cust)

func reception_need_summary() -> Dictionary:
	var rules := reception_need_rules()
	var active := reception_needs_active()
	var entries: Array = []
	var owned_count := 0
	for need in reception_needs():
		var entry: Dictionary = need.duplicate(true)
		var owned := reception_need_equipment_owned(str(need.get("id", "")))
		entry["owned"] = owned
		if owned:
			owned_count += 1
		entries.append(entry)
	var waiting := 0
	var satisfied := 0
	var by_need: Dictionary = {}
	for cust in customers:
		if not customer_is_waiting(cust):
			continue
		waiting += 1
		var nid := customer_need_id(cust)
		by_need[nid] = int(by_need.get(nid, 0)) + 1
		if active and customer_need_satisfied(cust):
			satisfied += 1
	return {
		"active": active, "rules": rules, "needs": entries,
		"owned_count": owned_count, "needs_total": entries.size(),
		"waiting": waiting, "satisfied": satisfied, "unmet": waiting - satisfied,
		"waiting_by_need": by_need,
	}

# ───────────────────────────── Plan de rénovation ─────────────────────────────
# Plan dérivé de l'état sauvegardé (aucun champ supplémentaire) : tâches par pièce
# (ouverture, équipements, besoin de personnel couvert) et par niveau de boutique
# (objectifs de progression). La complétion globale en pourcentage débloque les
# paliers de bonus (vitesse, satisfaction, patience, revenus de réparation).

func renovation_plan() -> Dictionary:
	return c.get("renovation", {})

func renovation_milestones() -> Array:
	return renovation_plan().get("milestones", [])

func renovation_shop_phases() -> Array:
	return renovation_plan().get("shop_tasks", [])

func _reno_percent(done: int, total: int) -> int:
	if total <= 0:
		return 0
	return clampi(int(floor(100.0 * float(done) / float(total))), 0, 100)

func renovation_room_tasks(room_id: String) -> Array:
	## Tâches d'une pièce : ouvrir, installer chaque équipement, couvrir le personnel.
	var tasks: Array = []
	if room_def(room_id).is_empty():
		return tasks
	var unlocked: bool = unlocked_rooms.has(room_id)
	tasks.append({"id": "open", "type": "room_open", "label": "Ouvrir la pièce", "done": unlocked})
	for item in room_build_items(room_id):
		var iid := str(item.get("id", ""))
		tasks.append({
			"id": "item_" + iid, "type": "room_item", "item_id": iid,
			"label": "Installer : %s" % str(item.get("name", iid)),
			"hint": str(item.get("effect", "")),
			"done": is_room_item_purchased(room_id, iid),
		})
	var staff_def := room_staff_def(room_id)
	if not staff_def.is_empty():
		var entry := staffing_room_entry(room_id)
		var hint := "Ouvrir la pièce d'abord"
		if unlocked:
			hint = "Effectif : %d / %d %s" % [int(entry.get("hired", 0)), int(entry.get("total_required", 0)), str(entry.get("worker_label_plural", "")).to_lower()]
		tasks.append({
			"id": "staff", "type": "staff_covered",
			"label": "Couvrir le besoin : %s" % str(entry.get("need_name", "Personnel")),
			"hint": hint,
			"done": unlocked and str(entry.get("state", "")) == "complete",
		})
	return tasks

func _renovation_shop_task_done(task: Dictionary) -> bool:
	match str(task.get("type", "")):
		"shop_level":
			return shop_level_index >= int(task.get("value", 0))
		"repairs":
			return repairs_completed >= int(task.get("value", 0))
		"reputation":
			return reputation >= float(task.get("value", 0.0))
		"technicians":
			return hired_tech_count() >= int(task.get("value", 0))
		"cashiers":
			return hired_cashier_count() >= int(task.get("value", 0))
		"training":
			return completed_trainings.has(str(task.get("value", "")))
		"contracts":
			return contracts_completed.size() >= int(task.get("value", 0))
		"cash_desk":
			return cash_desk_level >= int(task.get("value", 0))
		"benches":
			return bench_levels.size() >= int(task.get("value", 0))
	return false

func renovation_shop_task_entries(level_index: int) -> Array:
	var out: Array = []
	for phase in renovation_shop_phases():
		if int(phase.get("level", -1)) != level_index:
			continue
		for task in phase.get("tasks", []):
			var entry: Dictionary = task.duplicate(true)
			entry["done"] = _renovation_shop_task_done(task)
			entry["level"] = level_index
			out.append(entry)
		return out
	return out

func _reno_done_count(tasks: Array) -> int:
	var done := 0
	for task in tasks:
		if bool(task.get("done", false)):
			done += 1
	return done

func renovation_room_summary(room_id: String) -> Dictionary:
	var tasks := renovation_room_tasks(room_id)
	var done := _reno_done_count(tasks)
	var room := room_def(room_id)
	return {
		"room_id": room_id,
		"room_name": room_name(room_id),
		"shop_level": int(room.get("shop_level", 0)),
		"tasks": tasks,
		"done": done,
		"total": tasks.size(),
		"percent": _reno_percent(done, tasks.size()),
		"completed": not tasks.is_empty() and done >= tasks.size(),
	}

func _renovation_phase_entry(level_index: int, room_summaries: Array = []) -> Dictionary:
	## Vue « par niveau de boutique » : objectifs du niveau + tâches des pièces
	## rattachées à ce niveau (même découpage que le plan global, sans doublon).
	var phase: Dictionary = {}
	for p in renovation_shop_phases():
		if int(p.get("level", -1)) == level_index:
			phase = p
			break
	var shop_tasks := renovation_shop_task_entries(level_index)
	var room_groups: Array = []
	var done := 0
	var total := 0
	for task in shop_tasks:
		total += 1
		if bool(task.get("done", false)):
			done += 1
	var source_rooms: Array = room_summaries
	if source_rooms.is_empty():
		for room in c.rooms:
			if int(room.get("shop_level", 0)) != level_index:
				continue
			source_rooms.append(renovation_room_summary(str(room.id)))
	for rs_variant in source_rooms:
		var rs: Dictionary = rs_variant
		if int(rs.get("shop_level", 0)) != level_index:
			continue
		total += int(rs.total)
		done += int(rs.done)
		room_groups.append({"room_id": str(rs.room_id), "room_name": str(rs.room_name), "done": int(rs.done), "total": int(rs.total), "percent": int(rs.percent), "tasks": rs.tasks})
	return {
		"level": level_index,
		"shop_id": str(phase.get("shop_id", "")),
		"title": str(phase.get("title", "Niveau %d" % (level_index + 1))),
		"desc": str(phase.get("desc", "")),
		"shop_tasks": shop_tasks,
		"rooms": room_groups,
		"done": done,
		"total": total,
		"percent": _reno_percent(done, total),
	}

func renovation_phase_summary(level_index: int) -> Dictionary:
	return _renovation_phase_entry(level_index)

func _renovation_progress_key() -> String:
	## Empreinte de l'état sauvegardé dont dépend la complétion (aucune écriture).
	var rooms_sig := ""
	for room in c.rooms:
		var rid := str(room.id)
		rooms_sig += "1" if unlocked_rooms.has(rid) else "0"
		var owned: Dictionary = room_items.get(rid, {})
		var owned_n := 0
		for item in room_build_items(rid):
			if owned.has(str(item.get("id", ""))):
				owned_n += 1
		rooms_sig += str(owned_n) + ","
	return "%s|%d|%d|%d|%d|%d|%d|%d|%d|%d" % [
		rooms_sig, shop_level_index, repairs_completed, int(floor(reputation)),
		hired_tech_count(), hired_cashier_count(),
		1 if completed_trainings.has("training_diagnostic") else 0,
		contracts_completed.size(), cash_desk_level, bench_levels.size(),
	]

func renovation_progress() -> Dictionary:
	## Complétion globale dérivée : tâches de pièce (source unique renovation_room_tasks)
	## + objectifs de niveau. Cache indexé sur l'état pour ne pas reconstruire les
	## 71 tâches à chaque tick de réparation.
	var key := _renovation_progress_key()
	if key == _reno_progress_cache_key and not _reno_progress_cache.is_empty():
		return _reno_progress_cache.duplicate()
	var done := 0
	var total := 0
	for room in c.rooms:
		var tasks := renovation_room_tasks(str(room.id))
		total += tasks.size()
		done += _reno_done_count(tasks)
	for phase in renovation_shop_phases():
		for task in phase.get("tasks", []):
			total += 1
			if _renovation_shop_task_done(task):
				done += 1
	_reno_progress_cache_key = key
	_reno_progress_cache = {"done": done, "total": total, "percent": _reno_percent(done, total)}
	return _reno_progress_cache.duplicate()

func renovation_next_milestone(percent: int = -1) -> Dictionary:
	var pct := percent if percent >= 0 else int(renovation_progress().get("percent", 0))
	for m in renovation_milestones():
		if pct < int(m.get("percent", 0)):
			var out: Dictionary = m.duplicate(true)
			out["unlocked"] = false
			return out
	return {}

func renovation_bonus(stat: String) -> float:
	var pct := int(renovation_progress().get("percent", 0))
	var total := 0.0
	for m in renovation_milestones():
		if pct >= int(m.get("percent", 0)):
			total += float(m.get("bonus", {}).get(stat, 0.0))
	return total

func renovation_plan_summary() -> Dictionary:
	var rooms: Array = []
	var rooms_done := 0
	var rooms_total := 0
	for room in c.rooms:
		var rs := renovation_room_summary(str(room.id))
		rooms.append(rs)
		rooms_done += int(rs.done)
		rooms_total += int(rs.total)
	var phases: Array = []
	var shop_done := 0
	var shop_total := 0
	for i in c.shop_levels.size():
		var phase := _renovation_phase_entry(i, rooms)
		phases.append(phase)
		for task in phase.get("shop_tasks", []):
			shop_total += 1
			if bool(task.get("done", false)):
				shop_done += 1
	var total := rooms_total + shop_total
	var done := rooms_done + shop_done
	var pct := _reno_percent(done, total)
	var milestones: Array = []
	var unlocked_count := 0
	var next_milestone: Dictionary = {}
	for m in renovation_milestones():
		var entry: Dictionary = m.duplicate(true)
		entry["unlocked"] = pct >= int(entry.get("percent", 0))
		if bool(entry.unlocked):
			unlocked_count += 1
		elif next_milestone.is_empty():
			next_milestone = entry.duplicate(true)
		milestones.append(entry)
	var bonuses := {"speed": 0.0, "satisfaction": 0.0, "patience": 0.0, "payout": 0.0}
	for m in milestones:
		if bool(m.get("unlocked", false)):
			var b: Dictionary = m.get("bonus", {})
			for key in bonuses.keys():
				bonuses[key] = float(bonuses[key]) + float(b.get(key, 0.0))
	return {
		"done": done, "total": total, "percent": pct,
		"rooms_done": rooms_done, "rooms_total": rooms_total,
		"shop_done": shop_done, "shop_total": shop_total,
		"rooms": rooms, "phases": phases,
		"milestones": milestones,
		"unlocked_milestones": unlocked_count,
		"next_milestone": next_milestone,
		"bonuses": bonuses,
	}

func _rows_renovation() -> Array:
	## Détail du plan dans l'onglet BOUTIQUE : global, paliers, niveaux, pièces.
	var rows: Array = []
	var summary := renovation_plan_summary()
	rows.append(_section("PLAN DE RÉNOVATION"))
	var sub := "Pièces : %d / %d tâches · Niveaux de boutique : %d / %d tâches" % [int(summary.rooms_done), int(summary.rooms_total), int(summary.shop_done), int(summary.shop_total)]
	var next_m: Dictionary = summary.get("next_milestone", {})
	if not next_m.is_empty():
		sub += " · Prochain palier : %d %% (%s)" % [int(next_m.percent), str(next_m.name)]
	else:
		sub += " · Tous les paliers sont débloqués"
	var plan_row := _info_row("Rénovation globale : %d %% (%d / %d tâches)" % [int(summary.percent), int(summary.done), int(summary.total)], sub)
	plan_row["renov_plan"] = true
	rows.append(plan_row)
	rows.append(_section("PALIERS — BONUS"))
	for m in summary.milestones:
		var unlocked := bool(m.unlocked)
		var m_sub := "Bonus : %s · %s" % [str(m.get("bonus_text", "")), "Débloqué" if unlocked else "À venir"]
		if not unlocked:
			var needed := int(ceil(float(int(m.percent)) * float(summary.total) / 100.0)) - int(summary.done)
			m_sub += " · encore %s" % _plur(maxi(1, needed), "tâche")
		rows.append(_info_row("%d %% — %s" % [int(m.percent), str(m.name)], m_sub))
	var levels_section := _section("PAR NIVEAU DE BOUTIQUE")
	levels_section["collapse"] = "renov_detail"
	rows.append(levels_section)
	for phase in summary.phases:
		var phase_sub := "%d / %d tâches" % [int(phase.done), int(phase.total)]
		var pending: Array = []
		for task in phase.shop_tasks:
			if not bool(task.done):
				pending.append(str(task.label))
		for rg in phase.rooms:
			for task in rg.tasks:
				if not bool(task.done):
					pending.append("%s : %s" % [str(rg.room_name), str(task.label)])
		if pending.is_empty():
			phase_sub += " · terminé"
		else:
			phase_sub += " · reste : " + ", ".join(pending.slice(0, 3))
			if pending.size() > 3:
				phase_sub += "…"
		var phase_row := _info_row("%s — %d %%" % [str(phase.title), int(phase.percent)], phase_sub)
		phase_row["collapse"] = "renov_detail"
		rows.append(phase_row)
	var rooms_section := _section("PAR PIÈCE")
	rooms_section["collapse"] = "renov_detail"
	rows.append(rooms_section)
	for rs in summary.rooms:
		var room_sub := "%d / %d tâches" % [int(rs.done), int(rs.total)]
		if bool(rs.completed):
			room_sub += " · rénovée"
		else:
			for task in rs.tasks:
				if not bool(task.done):
					room_sub += " · prochaine tâche : %s" % str(task.label)
					break
		var room_row := _info_row("%s — %d %%" % [str(rs.room_name), int(rs.percent)], room_sub)
		room_row["collapse"] = "renov_detail"
		rows.append(room_row)
	return rows

func _role_for_employee(emp: Dictionary) -> Dictionary:
	var is_cashier := str(emp.get("role_type", "technician")) == "cashier"
	var list: Array = c.cashier_roles if is_cashier else c.tech_roles
	var rid := str(emp.get("role_id", ""))
	var role := _find_def(list, rid)
	if role.is_empty():
		role = _base_role(list)
	return role

func promote_technician(target_role_id: String, employee_id: String) -> bool:
	return _promote_employee(employee_id, target_role_id, "technician")

func promote_cashier(target_role_id: String, employee_id: String) -> bool:
	return _promote_employee(employee_id, target_role_id, "cashier")

func _promote_employee(employee_id: String, target_role_id: String, role_type: String) -> bool:
	var emp := employee_by_id(employee_id)
	if emp.is_empty() or emp_id_not_employee(emp) or str(emp.get("role_type", "technician")) != role_type:
		return false
	var list: Array = c.cashier_roles if role_type == "cashier" else c.tech_roles
	var current := _role_for_employee(emp)
	var target := _find_def(list, target_role_id)
	if target.is_empty() or str(target.promote_from) != str(current.id):
		_toast("Promotion indisponible.", "warning")
		return false
	var cost := float(target.promo_cost)
	if money < cost:
		_toast("Fonds insuffisants pour cette promotion.", "warning")
		return false
	_add_money_no_notify(-cost)
	# La promotion conserve les gains acquis en montant de niveau (vitesse, qualité, salaire).
	var old_speed := float(emp.speed)
	var old_quality := float(emp.get("quality", 1.0))
	var old_wage := float(emp.daily_wage)
	var is_cashier_role := role_type == "cashier"
	var old_base_speed := float(current.get("intake_speed", 1.0)) if is_cashier_role else float(current.get("speed", 1.0))
	var old_base_quality := 1.0 if is_cashier_role else float(current.get("quality", 1.0))
	var old_base_wage := float(current.get("wage", old_wage))
	var bonus_speed := maxf(0.0, old_speed - old_base_speed)
	var bonus_quality := maxf(0.0, old_quality - old_base_quality)
	var bonus_wage := maxf(0.0, old_wage - old_base_wage)
	emp.role_id = target.id
	emp.name = target.name
	emp.daily_wage = float(target.promo_wage) + bonus_wage
	if is_cashier_role:
		emp.speed = float(target.intake_speed) + bonus_speed
		emp.quality = 1.0
	else:
		emp.level = max(int(emp.level), int(target.min_level))
		emp.speed = float(target.speed) + bonus_speed
		emp.quality = float(target.quality) + bonus_quality
		emp.spec = str(target.spec)
	_notify()
	_toast("%s promu(e) : %s" % [emp.name, target.name], "success")
	return true

func emp_id_not_employee(emp: Dictionary) -> bool:
	return str(emp.get("id", "")) == FREE_AGENT

func upgrade_technician(employee_id: String) -> bool:
	return _upgrade_employee(employee_id, "technician")

func upgrade_cashier(employee_id: String) -> bool:
	return _upgrade_employee(employee_id, "cashier")

func _upgrade_employee(employee_id: String, role_type: String) -> bool:
	var emp := employee_by_id(employee_id)
	if emp.is_empty() or emp_id_not_employee(emp) or str(emp.get("role_type", "technician")) != role_type:
		return false
	var role := _role_for_employee(emp)
	if int(emp.level) >= int(role.max_level):
		return false
	var cost := float(round(float(role.lvl_cost_base) + float(role.lvl_cost_step) * (int(emp.level) - 1)))
	if money < cost:
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-cost)
	emp.level = int(emp.level) + 1
	emp.daily_wage = float(emp.daily_wage) + float(role.lvl_wage_inc)
	if role_type == "cashier":
		emp.speed = float(emp.speed) + float(role.lvl_intake_step)
	else:
		emp.speed = float(emp.speed) + float(role.lvl_speed_step)
		emp.quality = float(emp.quality) + float(role.lvl_quality_step)
	_notify()
	_toast("%s passe niveau %d (salaire %s/min)." % [emp.name, int(emp.level), fmt_money(float(emp.daily_wage))], "success")
	return true

func level_up_cost(emp: Dictionary) -> float:
	var role := _role_for_employee(emp)
	return float(round(float(role.lvl_cost_base) + float(role.lvl_cost_step) * (int(emp.level) - 1)))

func _fire_employee(emp: Dictionary, reason: String) -> void:
	var emp_id := str(emp.id)
	for i in range(employees.size() - 1, -1, -1):
		if employees[i].get("id", "") == emp_id:
			employees.remove_at(i)
			break
	_cancel_employee_tasks(emp_id)
	for bid in bench_staff.keys():
		if bench_staff[bid] == emp_id:
			bench_staff[bid] = ""
			bench_present.erase(bid)
			# La réparation en cours retourne en file : un autre technicien peut la reprendre.
			bench_jobs[bid] = null
	employees_count = employees.size()
	ensure_all_techs_assigned()
	_toast("%s quitte l'atelier (%s)." % [emp.name, reason], "warning")

func fire_employee(employee_id: String) -> bool:
	## Licenciement volontaire : libère le salaire et l'établi ; le gérant gratuit revient s'il ne reste aucun technicien.
	if employee_id == "" or employee_id == FREE_AGENT:
		return false
	var found := false
	for e in employees:
		if str(e.get("id", "")) == employee_id:
			found = true
			break
	if not found:
		return false
	var emp := employee_by_id(employee_id)
	if emp.is_empty() or emp_id_not_employee(emp):
		return false
	_fire_employee(emp, "licenciement")
	_notify()
	return true

func _cancel_employee_tasks(employee_id: String) -> void:
	for i in range(intakes.size() - 1, -1, -1):
		if intakes[i].employee_id == employee_id:
			var cust := customer_by_id(intakes[i].customer_id)
			if not cust.is_empty():
				cust.is_in_intake = false
			intakes.remove_at(i)
	for i in range(checkouts.size() - 1, -1, -1):
		if checkouts[i].employee_id == employee_id:
			checkouts.remove_at(i)
	worker_at_counter.erase(employee_id)

# ───────────────────────────── Staff des établis ─────────────────────────────

func bench_assigned_employee(bench_id: String) -> String:
	return str(bench_staff.get(bench_id, ""))

func bench_operator(bench_id: String) -> Dictionary:
	var eid := bench_assigned_employee(bench_id)
	if eid == "":
		return {}
	return employee_by_id(eid)

func is_bench_staffed(bench_id: String) -> bool:
	if not bench_levels.has(bench_id):
		return false
	var eid := bench_assigned_employee(bench_id)
	if eid == "":
		return false
	if eid == FREE_AGENT:
		return hired_tech_count() == 0
	var emp := employee_by_id(eid)
	return not emp.is_empty() and str(emp.get("role_type", "")) == "technician"

func ensure_all_techs_assigned() -> void:
	for bench_id in bench_levels.keys():
		if not bench_staff.has(bench_id):
			bench_staff[bench_id] = ""
	# Les techniciens réels remplacent le gérant gratuit.
	if hired_tech_count() > 0:
		for bench_id in bench_levels.keys():
			if bench_staff[bench_id] == FREE_AGENT:
				bench_staff[bench_id] = ""
				bench_present.erase(bench_id)
	# Nettoie les affectations orphelines.
	for bench_id in bench_levels.keys():
		var eid := str(bench_staff.get(bench_id, ""))
		if eid != "" and eid != FREE_AGENT:
			var emp := employee_by_id(eid)
			if emp.is_empty() or str(emp.get("role_type", "")) != "technician":
				bench_staff[bench_id] = ""
				bench_present.erase(bench_id)
	# Affecte chaque technicien sans établi à un établi libre.
	for emp in tech_employees():
		var eid := str(emp.id)
		var has_bench := false
		for bench_id in bench_levels.keys():
			if bench_staff.get(bench_id, "") == eid:
				has_bench = true
				break
		if has_bench:
			continue
		for bench_id in bench_levels.keys():
			if str(bench_staff.get(bench_id, "")) == "":
				bench_staff[bench_id] = eid
				bench_present.erase(bench_id)
				break
	# Le gérant gratuit occupe le premier établi seulement s'il n'y a aucun technicien.
	if hired_tech_count() == 0 and bench_levels.has("bench_1") and str(bench_staff.get("bench_1", "")) == "":
		bench_staff["bench_1"] = FREE_AGENT
		bench_present.erase("bench_1")
	for bench_id in bench_present.keys():
		if not is_bench_staffed(bench_id):
			bench_present.erase(bench_id)
	# Synchronise l'établi courant de chaque employé.
	for emp in employees:
		if str(emp.get("role_type", "technician")) == "technician":
			emp.assigned_bench = ""
			for bench_id in bench_levels.keys():
				if bench_staff.get(bench_id, "") == emp.id:
					emp.assigned_bench = bench_id
					break
		else:
			emp.assigned_bench = ""
	for bench_id in bench_levels.keys():
		if not bench_jobs.has(bench_id):
			bench_jobs[bench_id] = null
		if not bench_completed.has(bench_id):
			bench_completed[bench_id] = null

func has_any_staffed_bench() -> bool:
	for bench_id in bench_levels.keys():
		if is_bench_staffed(bench_id):
			return true
	return false

func staffed_bench_count() -> int:
	var n := 0
	for bench_id in bench_levels.keys():
		if is_bench_staffed(bench_id):
			n += 1
	return n

# ───────────────────────────── Achat d'établis ─────────────────────────────

func slot_def(bench_id: String) -> Dictionary:
	return _find_def(c.bench_slots, bench_id)

func next_free_bench_slot() -> Dictionary:
	for slot in c.bench_slots:
		if not bench_levels.has(slot.id):
			return slot
	return {}

func bench_tier_index(bench_id: String) -> int:
	return clampi(int(bench_levels.get(bench_id, 0)), 0, c.bench_tiers.size() - 1)

func bench_tier(bench_id: String) -> Dictionary:
	return c.bench_tiers[bench_tier_index(bench_id)]

func next_bench_tier(bench_id: String) -> Dictionary:
	if not bench_levels.has(bench_id):
		return {}
	var idx := bench_tier_index(bench_id) + 1
	if idx < c.bench_tiers.size():
		return c.bench_tiers[idx]
	return {}

func is_room_unlocked_for_slot(slot_id: String) -> bool:
	for room in c.rooms:
		if room.get("slots", []).has(slot_id):
			return unlocked_rooms.has(room.id)
	return true

func purchase_workbench() -> bool:
	var slot := next_free_bench_slot()
	if slot.is_empty():
		_toast("Tous les emplacements d'établis sont occupés.", "warning")
		return false
	if bench_levels.size() >= max_benches():
		_toast("Capacité maximale d'établis atteinte : améliorez la boutique.", "warning")
		return false
	if not is_room_unlocked_for_slot(slot.id):
		_toast("Débloquez d'abord la pièce « %s »." % room_name(slot.gating_room), "warning")
		return false
	var cost := float(c.new_bench_cost)
	if money < cost:
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-cost)
	bench_levels[slot.id] = 0
	bench_staff[slot.id] = ""
	bench_jobs[slot.id] = null
	bench_completed[slot.id] = null
	purchased_ids[slot.id] = true
	ensure_all_techs_assigned()
	for emp in employees:
		emp.assigned_bench = _assigned_bench_of(emp.id)
	bench_added.emit(slot.id)
	_notify()
	_toast("Nouvel établi installé : %s (Basique)." % slot.label, "success")
	return true

func _assigned_bench_of(employee_id: String) -> String:
	for bench_id in bench_levels.keys():
		if bench_staff.get(bench_id, "") == employee_id:
			return bench_id
	return ""

func upgrade_workbench(bench_id: String) -> bool:
	if not bench_levels.has(bench_id):
		return false
	var nxt := next_bench_tier(bench_id)
	if nxt.is_empty():
		return false
	var cost := float(nxt.cost)
	if money < cost:
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-cost)
	bench_levels[bench_id] = bench_tier_index(bench_id) + 1
	purchased_ids[nxt.id] = true
	bench_updated.emit(bench_id)
	_notify()
	_toast("%s amélioré : %s." % [slot_def(bench_id).get("label", bench_id), nxt.name], "success")
	return true

# ───────────────────────────── Pièces ─────────────────────────────

func get_room_unlocked_at_shop(shop_idx: int) -> Dictionary:
	# Priorite aux pieces interieures (l'Accueil, la Reserve...) sur les parcelles exterieures.
	var fallback := {}
	for room in c.rooms:
		if int(room.shop_level) == shop_idx and room.id != "main_workshop":
			if not bool(room.get("exterior", false)):
				return room
			if fallback.is_empty():
				fallback = room
	return fallback

func room_build_items(room_id: String) -> Array:
	return c.room_items.get(room_id, [])

func get_room_progress(room_id: String) -> int:
	var defs := room_build_items(room_id)
	var owned: Dictionary = room_items.get(room_id, {})
	var n := 0
	for item in defs:
		if owned.has(item.id):
			n += 1
	return n

func get_room_max_progress(room_id: String) -> int:
	return room_build_items(room_id).size()

func next_room_item(room_id: String) -> Dictionary:
	var owned: Dictionary = room_items.get(room_id, {})
	for item in room_build_items(room_id):
		if not owned.has(item.id):
			return item
	return {}

func is_room_item_purchased(room_id: String, item_id: String) -> bool:
	var owned: Dictionary = room_items.get(room_id, {})
	return owned.has(item_id)

func room_item_def(room_id: String, item_id: String) -> Dictionary:
	for item in room_build_items(room_id):
		if typeof(item) == TYPE_DICTIONARY and str((item as Dictionary).get("id", "")) == item_id:
			return item
	return {}

func room_item_level_cap(room_id: String, item_id: String) -> int:
	## Niveau maximal utile : 1 pour un module non améliorable (poste de base), sinon ROOM_ITEM_MAX_LEVEL.
	if room_item_def(room_id, item_id).is_empty() or not c.room_bonuses.has(item_id):
		return 1
	return ROOM_ITEM_MAX_LEVEL

func room_item_level(room_id: String, item_id: String) -> int:
	## 0 = module non installé ; sinon niveau 1..plafond du module.
	if not is_room_item_purchased(room_id, item_id):
		return 0
	var by_room: Dictionary = room_item_levels.get(room_id, {})
	return clampi(int(by_room.get(item_id, 1)), 1, room_item_level_cap(room_id, item_id))

func get_room_upgrade_progress(room_id: String) -> int:
	## Avancement complet de la pièce : somme des niveaux des modules installés.
	var total := 0
	for raw in room_build_items(room_id):
		var item: Dictionary = raw
		total += room_item_level(room_id, str(item.get("id", "")))
	return total

func get_room_upgrade_max_progress(room_id: String) -> int:
	## Plafond de la pièce : 1 pour le poste de base, ROOM_ITEM_MAX_LEVEL pour les modules améliorables.
	var total := 0
	for raw in room_build_items(room_id):
		var item: Dictionary = raw
		total += room_item_level_cap(room_id, str(item.get("id", "")))
	return total

func is_room_fully_upgraded(room_id: String) -> bool:
	## Vrai quand tous les modules sont installés et au niveau maximal : la barre orange est pleine.
	var max_p := get_room_upgrade_max_progress(room_id)
	return max_p > 0 and get_room_upgrade_progress(room_id) >= max_p

func room_item_bonus_multiplier(level: int) -> float:
	return 1.0 + ROOM_ITEM_UPGRADE_BONUS_STEP * float(maxi(0, level - 1))

func _fmt_effect_number(v: float) -> String:
	var s := fmt_num(v, 1)
	if s.ends_with(",0"):
		s = s.left(s.length() - 2)
	return s

func room_item_effects(room_id: String, item_id: String, level: int = 1) -> Array:
	## Source unique des effets d'un module, pour le texte complet et les pastilles du HUD :
	## {kind, value, short, full, need_id?}, dérivés de `content.room_bonuses` multipliés
	## par le bonus de niveau (comme `_room_bonus` et les gains d'installation).
	var bonuses: Dictionary = c.room_bonuses.get(item_id, {})
	var mult := room_item_bonus_multiplier(maxi(1, level))
	var out: Array = []
	if bonuses.has("instant_rep"):
		var rep_v := float(bonuses.instant_rep) * mult
		out.append({"kind": "instant_rep", "value": rep_v, "short": "+%s" % _fmt_effect_number(rep_v), "full": "+%s réputation" % _fmt_effect_number(rep_v)})
	if bonuses.has("speed"):
		var sp_v := float(bonuses.speed) * mult * 100.0
		out.append({"kind": "speed", "value": sp_v, "short": "+%s %%" % _fmt_effect_number(sp_v), "full": "+%s %% vitesse de réparation" % _fmt_effect_number(sp_v)})
	if bonuses.has("quality"):
		var qu_v := float(bonuses.quality) * mult * 100.0
		out.append({"kind": "quality", "value": qu_v, "short": "+%s %%" % _fmt_effect_number(qu_v), "full": "+%s %% qualité de réparation" % _fmt_effect_number(qu_v)})
	if bonuses.has("satisfaction"):
		var sa_v := float(bonuses.satisfaction) * mult * 100.0
		out.append({"kind": "satisfaction", "value": sa_v, "short": "+%s %%" % _fmt_effect_number(sa_v), "full": "+%s %% satisfaction" % _fmt_effect_number(sa_v)})
	if bonuses.has("patience"):
		var pa_v := float(bonuses.patience) * mult
		out.append({"kind": "patience", "value": pa_v, "short": "+%s s" % _fmt_effect_number(pa_v), "full": "+%s s patience" % _fmt_effect_number(pa_v)})
	if bonuses.has("seats"):
		var seats := int(roundf(float(bonuses.seats) * mult))
		out.append({"kind": "seats", "value": float(seats), "short": "+%d" % seats, "full": "+%d %s d'attente" % [seats, "place" if seats <= 1 else "places"]})
	if bonuses.has("reception_speed"):
		var rs_v := float(bonuses.reception_speed) * mult * 100.0
		out.append({"kind": "reception_speed", "value": rs_v, "short": "+%s %%" % _fmt_effect_number(rs_v), "full": "+%s %% vitesse de réception" % _fmt_effect_number(rs_v)})
	if bonuses.has("contract_money"):
		var cm_v := float(bonuses.contract_money) * mult * 100.0
		out.append({"kind": "contract_money", "value": cm_v, "short": "+%s %%" % _fmt_effect_number(cm_v), "full": "+%s %% revenus des contrats" % _fmt_effect_number(cm_v)})
	if bonuses.has("xp"):
		var xp_v := float(bonuses.xp) * mult * 100.0
		out.append({"kind": "xp", "value": xp_v, "short": "+%s %%" % _fmt_effect_number(xp_v), "full": "+%s %% XP" % _fmt_effect_number(xp_v)})
	for need in reception_needs():
		if str(need.get("equipment", "")) == item_id:
			out.append({"kind": "need", "need_id": str(need.get("id", "")), "value": 0.0, "short": str(need.get("name", "")), "full": "satisfait « %s »" % str(need.get("name", ""))})
	if out.is_empty():
		var fallback := str(room_item_def(room_id, item_id).get("effect", ""))
		out.append({"kind": "effect", "value": 0.0, "short": fallback, "full": fallback})
	return out

func room_item_effect_text(room_id: String, item_id: String, level: int = 1) -> String:
	## Texte complet des effets (infobulles, journal) assemblé depuis `room_item_effects`.
	var parts: Array = []
	for raw in room_item_effects(room_id, item_id, level):
		var full := str((raw as Dictionary).get("full", ""))
		if full != "":
			parts.append(full)
	return ", ".join(parts)

func room_item_upgrade_cost(room_id: String, item_id: String) -> float:
	## Coût du prochain niveau (0 si module non installé, au niveau max ou non améliorable).
	var lvl := room_item_level(room_id, item_id)
	if lvl <= 0 or lvl >= ROOM_ITEM_MAX_LEVEL:
		return 0.0
	var item := room_item_def(room_id, item_id)
	var base := float(item.get("cost", 0.0))
	if base <= 0.0 or not c.room_bonuses.has(item_id):
		return 0.0
	return snappedf(base * ROOM_ITEM_UPGRADE_COST_RATIO * float(lvl), 5.0)

func can_upgrade_room_item(room_id: String, item_id: String) -> bool:
	if not unlocked_rooms.has(room_id):
		return false
	var cost := room_item_upgrade_cost(room_id, item_id)
	return cost > 0.0 and money >= cost

func upgrade_room_item(room_id: String, item_id: String) -> bool:
	if not unlocked_rooms.has(room_id):
		return false
	var lvl := room_item_level(room_id, item_id)
	var cost := room_item_upgrade_cost(room_id, item_id)
	if lvl <= 0 or lvl >= ROOM_ITEM_MAX_LEVEL or cost <= 0.0:
		return false
	if money < cost:
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-cost)
	if not room_item_levels.has(room_id):
		room_item_levels[room_id] = {}
	room_item_levels[room_id][item_id] = lvl + 1
	var bonus: Dictionary = c.room_bonuses.get(item_id, {})
	if bonus.has("instant_rep"):
		_add_rep_no_notify(float(bonus.instant_rep) * ROOM_ITEM_UPGRADE_BONUS_STEP)
	_promote_queue_customers()
	room_updated.emit(room_id)
	_notify()
	var def := room_item_def(room_id, item_id)
	_toast("Module amélioré : %s — niveau %d." % [str(def.get("name", item_id)), lvl + 1], "success")
	return true

func room_unlock_issues(room_id: String) -> Array:
	var issues: Array = []
	var room := room_def(room_id)
	if room.is_empty() or unlocked_rooms.has(room_id):
		return issues
	if shop_level_index < int(room.shop_level):
		var req_name: String = c.shop_levels[int(room.shop_level)].name
		issues.append("Boutique « %s » requise (actuelle : « %s »)." % [req_name, current_shop().name])
	if money < float(room.cost):
		issues.append("Il manque %s." % fmt_money(float(room.cost) - money))
	if reputation < float(room.rep):
		issues.append("Réputation %d requise (actuelle : %s)." % [int(room.rep), fmt_num(reputation, 1)])
	var req_room := str(room.required_room)
	if req_room != "":
		if not unlocked_rooms.has(req_room):
			issues.append("Débloquez d'abord %s." % room_name(req_room))
		elif int(room.required_level) > 0 and get_room_progress(req_room) < int(room.required_level):
			issues.append("%s doit atteindre le niveau %d (%d/%d)." % [room_name(req_room), int(room.required_level), get_room_progress(req_room), int(room.required_level)])
	for tid in room.get("required_trainings", []):
		if not completed_trainings.has(tid):
			issues.append("Formation requise : %s." % _name_for_id(tid))
	return issues

func room_benefit_tags(room_id: String) -> Array:
	## Avantages courts affichés dans la bande « AMÉLIORER » d'une pièce verrouillée : {kind, label}.
	var room := room_def(room_id)
	if room.is_empty():
		return []
	var found: Dictionary = {}
	for raw in room_build_items(room_id):
		var item: Dictionary = raw
		var bonuses: Dictionary = c.room_bonuses.get(str(item.get("id", "")), {})
		for key in bonuses.keys():
			found[str(key)] = true
	var labels := {
		"speed": "VITESSE", "quality": "QUALITÉ", "instant_rep": "RÉPUTATION",
		"satisfaction": "SATISFACTION", "seats": "PLACES", "patience": "PATIENCE",
		"reception_speed": "RÉCEPTION", "contract_money": "CONTRATS", "xp": "XP",
	}
	var out: Array = []
	for key in ["speed", "quality", "instant_rep", "satisfaction", "seats", "patience", "reception_speed", "contract_money", "xp"]:
		if found.has(key) and out.size() < 4:
			out.append({"kind": key, "label": str(labels[key])})
	if out.size() < 4 and (room.get("slots", []) as Array).size() > 0:
		out.append({"kind": "slots", "label": "ÉTABLIS"})
	if out.is_empty():
		var theme := str(room.get("theme", "")).to_upper()
		out.append({"kind": "theme", "label": theme if theme != "" else "PIÈCE"})
	return out

func room_unlock_requirements(room_id: String) -> Array:
	## Prérequis bloquants affichés dans la bande « REQUIERT » d'une pièce verrouillée :
	## {kind, text, met, ...} (rep, shop, room, training). Le personnel est un besoin
	## d'après déblocage (onglet EMPLOYÉS), jamais un prérequis de construction.
	var room := room_def(room_id)
	if room.is_empty():
		return []
	var out: Array = []
	var rep_req := float(room.get("rep", 0.0))
	if rep_req > 0.0:
		out.append({"kind": "rep", "value": rep_req, "text": fmt_num(rep_req, 0), "met": reputation >= rep_req})
	var shop_idx := int(room.get("shop_level", 0))
	if shop_idx > 0 and shop_idx < c.shop_levels.size():
		out.append({"kind": "shop", "value": float(shop_idx + 1), "name": str(c.shop_levels[shop_idx].name), "text": "NIV. %d" % (shop_idx + 1), "met": shop_level_index >= shop_idx})
	var req_room := str(room.get("required_room", ""))
	if req_room != "":
		var req_level := int(room.get("required_level", 0))
		var req_met: bool = unlocked_rooms.has(req_room) and (req_level <= 0 or get_room_progress(req_room) >= req_level)
		var req_txt := "%s · NIV. %d" % [room_name(req_room), req_level] if req_level > 0 else room_name(req_room)
		out.append({"kind": "room", "room_id": req_room, "name": room_name(req_room), "level": float(req_level), "text": req_txt, "met": req_met})
	for tid in room.get("required_trainings", []):
		var tname := _name_for_id(str(tid))
		out.append({"kind": "training", "id": str(tid), "name": tname, "text": tname, "met": completed_trainings.has(str(tid))})
	return out

func can_unlock_room(room_id: String) -> bool:
	if unlocked_rooms.has(room_id):
		return false
	return room_unlock_issues(room_id).is_empty()

func unlock_room(room_id: String) -> bool:
	var room := room_def(room_id)
	if room.is_empty() or unlocked_rooms.has(room_id):
		return false
	var issues := room_unlock_issues(room_id)
	if not issues.is_empty():
		_toast(str(issues[0]), "warning")
		return false
	_add_money_no_notify(-float(room.cost))
	unlocked_rooms[room_id] = true
	if not room_items.has(room_id):
		room_items[room_id] = {}
	ensure_all_techs_assigned()
	_promote_queue_customers()
	room_updated.emit(room_id)
	_notify()
	var need_suffix := ""
	var staff_def := room_staff_def(room_id)
	if not staff_def.is_empty():
		need_suffix = " — besoin : %s" % staff_need_text(int(staff_def.get("workers_required", 0)), str(staff_def.get("workers_type_required", "technician")))
	_toast("Pièce débloquée : %s%s." % [room.name, need_suffix], "success")
	return true

func _room_item_purchase_target(room_id: String, item_id: String = "") -> Dictionary:
	## Module ciblé par un achat : `item_id` explicite (tuile sélectionnée, façon PET) ou
	## sans identifiant le prochain module non installé dans l'ordre de la pièce.
	if not unlocked_rooms.has(room_id):
		return {}
	if item_id == "":
		return next_room_item(room_id)
	if is_room_item_purchased(room_id, item_id):
		return {}
	return room_item_def(room_id, item_id)

func can_purchase_room_item(room_id: String, item_id: String = "") -> bool:
	var item := _room_item_purchase_target(room_id, item_id)
	return not item.is_empty() and money >= float(item.cost)

func purchase_room_item(room_id: String, item_id: String = "") -> bool:
	var item := _room_item_purchase_target(room_id, item_id)
	if item.is_empty():
		return false
	if money < float(item.cost):
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-float(item.cost))
	if not room_items.has(room_id):
		room_items[room_id] = {}
	room_items[room_id][item.id] = true
	if not room_item_levels.has(room_id):
		room_item_levels[room_id] = {}
	room_item_levels[room_id][item.id] = 1
	var bonus: Dictionary = c.room_bonuses.get(item.id, {})
	if bonus.has("instant_rep"):
		_add_rep_no_notify(float(bonus.instant_rep))
	_advance_local_mission_for_equipment(1)
	_promote_queue_customers()
	room_updated.emit(room_id)
	_notify()
	_toast("Nouvel équipement : %s — %s." % [item.name, item.effect], "success")
	return true

# ───────────────────────────── Formations, outils, machines, recherche ─────────────────────────────

func is_training_completed(id: String) -> bool:
	return completed_trainings.has(id)

func training_prereqs_met(t: Dictionary) -> bool:
	return _prereqs_met(t.get("req", []))

func complete_training(id: String) -> bool:
	var t := _find_def(c.trainings, id)
	if t.is_empty() or completed_trainings.has(id):
		return false
	if not training_prereqs_met(t):
		_toast("Formation préalable requise.", "warning")
		return false
	if money < float(t.cost):
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-float(t.cost))
	completed_trainings[id] = true
	purchased_ids[id] = true
	_notify()
	_toast("Formation validée : %s." % t.name, "success")
	return true

func _purchase_unique(list: Array, id: String, kind: String) -> bool:
	var d := _find_def(list, id)
	if d.is_empty() or purchased_ids.has(id):
		return false
	if not _prereqs_met(d.get("req", [])):
		_toast("Prérequis manquants : %s." % _prereq_names(d.get("req", [])), "warning")
		return false
	if money < float(d.cost):
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-float(d.cost))
	purchased_ids[id] = true
	_notify()
	_toast("%s : %s." % [kind, d.name], "success")
	return true

func purchase_tool(id: String) -> bool:
	return _purchase_unique(c.tools, id, "Outil acheté")

func purchase_machine(id: String) -> bool:
	return _purchase_unique(c.machines, id, "Machine installée")

func purchase_research(id: String) -> bool:
	return _purchase_unique(c.research, id, "Recherche terminée")

# ───────────────────────────── Boutique, caisse, employés (actions) ─────────────────────────────

func upgrade_shop() -> bool:
	var nxt := next_shop()
	if nxt.is_empty():
		return false
	if reputation < float(nxt.rep):
		_toast("Réputation insuffisante (%d requise)." % int(nxt.rep), "warning")
		return false
	if money < float(nxt.cost):
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-float(nxt.cost))
	shop_level_index += 1
	purchased_ids[nxt.id] = true
	shop_updated.emit(shop_level_index)
	ensure_all_techs_assigned()
	_promote_queue_customers()
	_notify()
	_toast("Nouveau local : %s !" % nxt.name, "reward")
	return true

func upgrade_cash_desk() -> bool:
	var nxt := next_cash_desk()
	if nxt.is_empty():
		return false
	if reputation < float(nxt.rep):
		_toast("Réputation insuffisante (%d requise)." % int(nxt.rep), "warning")
		return false
	if money < float(nxt.cost):
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-float(nxt.cost))
	cash_desk_level += 1
	purchased_ids[nxt.id] = true
	cash_desk_updated.emit(cash_desk_level)
	_notify()
	_toast("Caisse améliorée : %s." % nxt.name, "success")
	return true

# ───────────────────────────── Contrats ─────────────────────────────

func is_contract_active(id: String) -> bool:
	return contracts_active.has(id)

func is_contract_completed(id: String) -> bool:
	return contracts_completed.has(id)

func contract_prereqs_met(def: Dictionary) -> bool:
	return _prereqs_met(def.get("req", []))

func start_contract(id: String) -> bool:
	var def := contract_by_id(id)
	if def.is_empty() or contracts_active.has(id) or contracts_completed.has(id):
		return false
	if not contract_prereqs_met(def):
		_toast("Prérequis manquants : %s." % _prereq_names(def.get("req", [])), "warning")
		return false
	if reputation < float(def.rep_req):
		_toast("Réputation insuffisante (%d requise)." % int(def.rep_req), "warning")
		return false
	contracts_active[id] = {"remaining": float(def.time), "progress": 0}
	_notify()
	_toast("Contrat activé : %s." % def.title, "info")
	return true

func _report_contract_progress(category: String) -> void:
	for id in contracts_active.keys():
		var def := contract_by_id(id)
		if def.is_empty():
			continue
		if not bool(def.any) and str(def.category) != category:
			continue
		contracts_active[id].progress = int(contracts_active[id].progress) + 1
		if int(contracts_active[id].progress) >= int(def.required):
			_complete_contract(id)

func _complete_contract(id: String) -> void:
	var def := contract_by_id(id)
	if def.is_empty() or not contracts_active.has(id):
		return
	contracts_active.erase(id)
	contracts_completed[id] = true
	purchased_ids[id] = true
	var money_bonus := 1.0 + _room_bonus("contract_money")
	var reward := float(def.money) * money_bonus
	_add_money_no_notify(reward)
	_add_rep_no_notify(float(def.rep))
	_toast("Contrat terminé : %s · +%s · +%d rép." % [def.title, fmt_money(reward), int(def.rep)], "reward")

func _tick_contracts(delta: float) -> void:
	for id in contracts_active.keys():
		if not contracts_active.has(id):
			continue
		var data: Dictionary = contracts_active[id]
		data.remaining = float(data.remaining) - delta
		if float(data.remaining) <= 0.0:
			contracts_active.erase(id)
			var def := contract_by_id(id)
			_toast("Contrat expiré : %s." % def.get("title", id), "warning")
			_notify()

# ───────────────────────────── Commandes express ─────────────────────────────
# Inspirées de Lumber Inc (emplacements de commandes, recharge, auto-commande) et
# de Prison Empire Tycoon (superviseur automatique). Emplacement 1 dès le départ,
# emplacement 2 avec la pièce Bureau, superviseur achetable ensuite.

func _express_slot_unlocked(idx: int) -> bool:
	return idx == 0 or unlocked_rooms.has("office")

func _express_waiting_slot(cooldown: float = 0.0) -> Dictionary:
	return {"active": false, "cooldown": cooldown}

func _new_express_order() -> Dictionary:
	var required := clampi(rng.randi_range(EXPRESS_MIN_REQUIRED, 7) + shop_level_index / 2, EXPRESS_MIN_REQUIRED, EXPRESS_MAX_REQUIRED)
	return {
		"active": true,
		"required": required,
		"progress": 0,
		"remaining": EXPRESS_ORDER_TIME,
		"reward": round(90.0 + 38.0 * required + 20.0 * shop_level_index),
		"rep": 6.0 + 2.5 * required,
	}

func _load_express_slot(raw_slot) -> Dictionary:
	if typeof(raw_slot) == TYPE_DICTIONARY and bool(raw_slot.get("active", false)):
		var req := clampi(int(raw_slot.get("required", EXPRESS_MIN_REQUIRED)), 1, EXPRESS_MAX_REQUIRED)
		return {
			"active": true, "required": req,
			"progress": clampi(int(raw_slot.get("progress", 0)), 0, req),
			"remaining": maxf(1.0, float(raw_slot.get("remaining", EXPRESS_ORDER_TIME))),
			"reward": clampf(float(raw_slot.get("reward", 100.0)), 1.0, 5000.0),
			"rep": clampf(float(raw_slot.get("rep", 1.0)), 0.0, 100.0),
		}
	var cd := maxf(0.0, float(raw_slot.get("cooldown", 0.0))) if typeof(raw_slot) == TYPE_DICTIONARY else 0.0
	return _express_waiting_slot(cd)

func _fmt_short_time(seconds: float) -> String:
	var s := int(ceil(maxf(0.0, seconds)))
	return "%d s" % s if s < 60 else "%d min %02d s" % [s / 60, s % 60]

func _tick_express(delta: float) -> void:
	var notify := false
	while express_slots.size() < EXPRESS_SLOT_COUNT:
		express_slots.append(_express_waiting_slot())
	for i in EXPRESS_SLOT_COUNT:
		if not _express_slot_unlocked(i):
			continue
		var slot: Dictionary = express_slots[i]
		var active := bool(slot.get("active", false))
		var field := "remaining" if active else "cooldown"
		var prev_sec := int(ceil(float(slot.get(field, 0.0))))
		slot[field] = maxf(0.0, float(slot.get(field, 0.0)) - delta)
		if float(slot[field]) <= 0.0:
			if active and not express_auto:
				express_slots[i] = _express_waiting_slot(EXPRESS_COOLDOWN)
				_toast("Commande express expirée (emplacement %d)." % (i + 1), "warning")
			else:
				express_slots[i] = _new_express_order()
				if active:
					_toast("Superviseur : commande express remplacée.", "info")
			notify = true
		elif int(ceil(float(slot[field]))) != prev_sec:
			notify = true
	if notify:
		_notify()

func _report_express_progress(silent: bool = false) -> void:
	var notify := false
	for i in mini(express_slots.size(), EXPRESS_SLOT_COUNT):
		var slot: Dictionary = express_slots[i]
		if not bool(slot.get("active", false)):
			continue
		slot["progress"] = int(slot.get("progress", 0)) + 1
		if int(slot.progress) < int(slot.required):
			continue
		var bonus := EXPRESS_SUPERVISOR_BONUS if express_auto else 0.0
		var payout := float(slot.reward) * (1.0 + _room_bonus("contract_money")) * (1.0 + bonus)
		_add_money_no_notify(payout)
		_add_rep_no_notify(float(slot.rep))
		_add_xp_no_notify(int(slot.required) * 4, not silent)
		notify = true
		if not silent:
			_toast("Commande express livrée : +%s · +%s rép." % [fmt_money(payout), fmt_num(float(slot.rep), 1)], "reward")
		express_slots[i] = _new_express_order() if express_auto else _express_waiting_slot(EXPRESS_COOLDOWN)
	if notify and not silent:
		_notify()

func purchase_express_supervisor() -> bool:
	if express_auto:
		return false
	if not unlocked_rooms.has("office"):
		_toast("Le superviseur requiert la pièce Bureau.", "warning")
		return false
	if money < EXPRESS_SUPERVISOR_COST:
		_toast("Fonds insuffisants pour le superviseur (%s)." % fmt_money(EXPRESS_SUPERVISOR_COST), "warning")
		return false
	_add_money_no_notify(-EXPRESS_SUPERVISOR_COST)
	express_auto = true
	# Relance immédiate des emplacements en recharge.
	while express_slots.size() < EXPRESS_SLOT_COUNT:
		express_slots.append(_express_waiting_slot())
	for i in EXPRESS_SLOT_COUNT:
		if _express_slot_unlocked(i) and not bool(express_slots[i].get("active", false)):
			express_slots[i] = _new_express_order()
	_toast("Superviseur de commandes embauché : relance immédiate et +%d %% de récompense." % _express_bonus_percent(), "success")
	_notify()
	return true

func _express_bonus_percent() -> int:
	return int(round(EXPRESS_SUPERVISOR_BONUS * 100.0))

func _rows_express() -> Array:
	var rows: Array = [_section("COMMANDES EXPRESS — %d EMPLACEMENTS" % EXPRESS_SLOT_COUNT)]
	for i in EXPRESS_SLOT_COUNT:
		var slot: Dictionary = express_slots[i] if i < express_slots.size() else {}
		var key := "express_slot_%d" % (i + 1)
		var title := "Emplacement %d" % (i + 1)
		if not _express_slot_unlocked(i):
			rows.append(_locked_row(key, title + " — verrouillé", "Débloquez la pièce Bureau pour ouvrir la commande express suivante.", "", "Bloqué"))
		elif bool(slot.get("active", false)):
			var req := int(slot.get("required", 1))
			var desc := "Commande express · Progression %d/%d · %s restantes" % [int(slot.get("progress", 0)), req, _fmt_short_time(float(slot.get("remaining", 0.0)))]
			var reward_txt := "Récompense : %s · +%s rép." % [fmt_money(float(slot.get("reward", 0.0))), fmt_num(float(slot.get("rep", 0.0)), 1)]
			var express_row := _locked_row(key, title + " — Réparer %d appareils" % req, desc, reward_txt, "En cours")
			express_row["express_progress"] = int(slot.get("progress", 0))
			express_row["express_required"] = req
			rows.append(express_row)
		else:
			rows.append(_locked_row(key, title + " — Recharge", "Nouvelle commande express dans %s." % _fmt_short_time(float(slot.get("cooldown", 0.0))), "", "Recharge"))
	var bonus_txt := "+%d %% de récompense" % _express_bonus_percent()
	if express_auto:
		rows.append(_locked_row("express_auto", "Superviseur de commandes", "Actif : relance immédiate des commandes livrées ou expirées et " + bonus_txt + ".", "", "Possédé"))
	else:
		var office_ok := unlocked_rooms.has("office")
		var can_buy := office_ok and money >= EXPRESS_SUPERVISOR_COST
		var reason := ""
		if not office_ok:
			reason = "Débloquez d'abord la pièce Bureau."
		elif money < EXPRESS_SUPERVISOR_COST:
			reason = "Fonds insuffisants (%s requis)." % fmt_money(EXPRESS_SUPERVISOR_COST)
		var subtitle := "Relance immédiate des commandes livrées ou expirées · " + bonus_txt
		rows.append(_action_row("express_auto", "Superviseur de commandes", subtitle, fmt_money(EXPRESS_SUPERVISOR_COST), Callable(self, "purchase_express_supervisor"), can_buy, reason, {"button": "EMBAUCHER"}))
	return rows

# ───────────────────────────── Cadeau quotidien, boost & bonus de retour ─────────────────────────────

func _today_number(day_number: int = -1) -> int:
	if day_number >= 0:
		return day_number
	return int(floor(Time.get_unix_time_from_system() / DAY_SECONDS))

func daily_available(day_number: int = -1) -> bool:
	return _today_number(day_number) > daily_last_day

func daily_upcoming_day(day_number: int = -1) -> int:
	var today := _today_number(day_number)
	if today > daily_last_day:
		if daily_last_day >= 0 and today == daily_last_day + 1 and daily_streak > 0:
			return (daily_streak % DAILY_REWARDS.size()) + 1
		return 1
	return clampi(daily_streak, 1, DAILY_REWARDS.size())

func daily_reward_for_day(day_idx: int) -> Dictionary:
	return DAILY_REWARDS[clampi(day_idx, 1, DAILY_REWARDS.size()) - 1]

func daily_claimed_days(day_number: int = -1) -> int:
	var today := _today_number(day_number)
	if today > daily_last_day:
		var next_day := daily_upcoming_day(day_number)
		return next_day - 1 if next_day > 1 else 0
	return clampi(daily_streak, 0, DAILY_REWARDS.size())

func claim_daily_reward(day_number: int = -1) -> bool:
	var today := _today_number(day_number)
	if today <= daily_last_day:
		_toast("Cadeau du jour déjà récupéré — revenez demain.", "info")
		return false
	var day_idx := daily_upcoming_day(day_number)
	var reward := daily_reward_for_day(day_idx)
	var bonus := float(reward.get("money", 0.0))
	var rep := float(reward.get("rep", 0.0))
	_add_money_no_notify(bonus)
	_add_rep_no_notify(rep)
	daily_last_day = today
	daily_streak = day_idx
	_toast("Cadeau du jour %d/%d : +%s · +%d rép." % [day_idx, DAILY_REWARDS.size(), fmt_money(bonus), int(rep)], "reward")
	_notify()
	return true

func boost_active() -> bool:
	return boost_remaining > 0.0

func boost_available() -> bool:
	return boost_remaining <= 0.0 and boost_cooldown <= 0.0

func boost_multiplier() -> float:
	return BOOST_MULT if boost_active() else 1.0

func activate_boost(silent: bool = false) -> bool:
	if boost_active():
		return false
	if boost_cooldown > 0.0:
		if not silent:
			_toast("Boost en recharge (%s)." % _fmt_short_time(boost_cooldown), "info")
		return false
	boost_remaining = BOOST_DURATION
	boost_cooldown = 0.0
	if not silent:
		_toast("Boost ×2 activé : réparations et accueil accélérés pendant %d s !" % int(BOOST_DURATION), "reward")
	_notify()
	return true

func grant_boost() -> void:
	boost_remaining = maxf(boost_remaining, BOOST_DURATION)
	boost_cooldown = 0.0
	_notify()

func _tick_boost(delta: float) -> void:
	if boost_remaining > 0.0:
		boost_remaining = maxf(0.0, boost_remaining - delta)
		if boost_remaining <= 0.0:
			boost_cooldown = BOOST_COOLDOWN
			_toast("Boost terminé — de nouveau disponible dans %d min." % int(BOOST_COOLDOWN / 60.0), "info")
			_notify()
	elif boost_cooldown > 0.0:
		boost_cooldown = maxf(0.0, boost_cooldown - delta)
		if boost_cooldown <= 0.0:
			_toast("Boost ×2 de nouveau disponible !", "success")
			_notify()

func claim_offline_bonus() -> bool:
	if last_offline_summary.is_empty():
		return false
	last_offline_summary = {}
	grant_boost()
	_toast("Bonus de retour : boost ×2 activé pendant %d s !" % int(BOOST_DURATION), "reward")
	return true

# ───────────────────────────── Politique qualité des pièces ─────────────────────────────
# Trois profils (Économique, Standard, Premium) sélectionnables dans la Réserve.
# Standard est neutre : coût ×1,00, qualité +0,00, seuil de garantie 3,40, satisfaction +0,00.
# Les effets s'appliquent au checkout (coût, qualité, avis, garantie) et au coût hors ligne.

func parts_policy_def() -> Dictionary:
	return c.get("parts_policy", {})

func parts_policy_profiles() -> Array:
	return parts_policy_def().get("profiles", [])

func parts_policy_def_by_id(policy_id: String) -> Dictionary:
	for profile in parts_policy_profiles():
		if typeof(profile) == TYPE_DICTIONARY and str(profile.get("id", "")) == policy_id:
			return profile
	return {}

func parts_policy_default() -> String:
	var fallback := str(parts_policy_def().get("default", "standard"))
	if not parts_policy_def_by_id(fallback).is_empty():
		return fallback
	var profiles := parts_policy_profiles()
	if not profiles.is_empty() and typeof(profiles[0]) == TYPE_DICTIONARY:
		return str(profiles[0].get("id", "standard"))
	return "standard"

func parts_policy_active_id() -> String:
	return parts_policy if not parts_policy_def_by_id(parts_policy).is_empty() else parts_policy_default()

func parts_policy_active() -> Dictionary:
	var profile := parts_policy_def_by_id(parts_policy_active_id())
	if profile.is_empty():
		var profiles := parts_policy_profiles()
		if not profiles.is_empty() and typeof(profiles[0]) == TYPE_DICTIONARY:
			profile = profiles[0]
	return profile

func parts_policy_room_id() -> String:
	return str(parts_policy_def().get("room_id", "storage"))

func can_select_parts_policy() -> bool:
	return unlocked_rooms.has(parts_policy_room_id())

func set_parts_policy(policy_id: String) -> bool:
	if parts_policy_def_by_id(policy_id).is_empty():
		return false
	if not can_select_parts_policy():
		_toast("Ouvrez la Réserve pour choisir la qualité des pièces.", "warning")
		return false
	if parts_policy == policy_id:
		return true
	parts_policy = policy_id
	_notify()
	_toast("Politique pièces : %s." % str(parts_policy_def_by_id(policy_id).get("name", policy_id)), "info")
	return true

func parts_policy_summary(policy_id: String = "") -> Dictionary:
	## Résumé normalisé d'un profil (ou du profil actif) : source unique pour les calculs
	## du jeu et l'affichage du sélecteur de la Réserve.
	var profile := parts_policy_def_by_id(policy_id) if policy_id != "" else parts_policy_def_by_id(parts_policy_active_id())
	if profile.is_empty():
		profile = parts_policy_active()
	var base_threshold := float(parts_policy_def().get("base_warranty_threshold", 3.4))
	return {
		"id": str(profile.get("id", "")),
		"name": str(profile.get("name", "")),
		"description": str(profile.get("description", "")),
		"cost_mult": maxf(0.0, float(profile.get("cost_mult", 1.0))),
		"quality_delta": float(profile.get("quality_delta", 0.0)),
		"satisfaction_delta": float(profile.get("satisfaction_delta", 0.0)),
		"warranty_threshold": clampf(base_threshold + float(profile.get("warranty_threshold_delta", 0.0)), 1.0, 5.0),
	}

func parts_policy_cost_mult() -> float:
	return float(parts_policy_summary().get("cost_mult", 1.0))

func parts_policy_quality_delta() -> float:
	return float(parts_policy_summary().get("quality_delta", 0.0))

func parts_policy_satisfaction_delta() -> float:
	return float(parts_policy_summary().get("satisfaction_delta", 0.0))

func parts_policy_warranty_threshold() -> float:
	return float(parts_policy_summary().get("warranty_threshold", 3.4))

# ───────────────────────────── Passe de réparation gratuite ─────────────────────────────
# Inspirée du Pass de réforme de Prison Empire Tycoon, sans étage payant ni gemme :
# 7 jours, 15 paliers de 100 points. Points au checkout (10 pts par réparation,
# +5 si le client est satisfait à 70 % ou plus) et hors ligne (5 pts par réparation
# hors ligne, plafonnés à 300 pts par retour). L'état est sauvegardé (points,
# paliers récupérés, saison, échéance) et les anciennes sauvegardes sans champ
# repair_pass reçoivent un passe neuf valide.

func repair_pass_def() -> Dictionary:
	return c.get("repair_pass", {})

func repair_pass_tiers() -> Array:
	return repair_pass_def().get("tiers", [])

func repair_pass_duration() -> float:
	return maxf(1.0, float(repair_pass_def().get("duration_days", 7))) * DAY_SECONDS

func _pass_now(now: float = -1.0) -> float:
	return Time.get_unix_time_from_system() if now < 0.0 else now

func _is_number_value(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT

func _default_repair_pass(now: float = -1.0) -> Dictionary:
	return {"season": 1, "points": 0, "claimed": [], "ends_at": _pass_now(now) + repair_pass_duration()}

func repair_pass_max_points() -> int:
	var tiers := repair_pass_tiers()
	if tiers.is_empty():
		return 0
	return int(tiers[tiers.size() - 1].get("points", 0))

func repair_pass_tier_def(tier_number: int) -> Dictionary:
	for def in repair_pass_tiers():
		if int(def.get("tier", 0)) == tier_number:
			return def
	return {}

func repair_pass_tier_claimed(tier_number: int) -> bool:
	var claimed: Array = repair_pass.get("claimed", [])
	return claimed.has(tier_number)

func repair_pass_tier_state(tier_number: int) -> String:
	## État unique d'un palier, partagé par les lignes et la frise de statut du HUD.
	var def := repair_pass_tier_def(tier_number)
	if def.is_empty():
		return "upcoming"
	if repair_pass_tier_claimed(tier_number):
		return "claimed"
	if int(repair_pass.get("points", 0)) >= int(def.get("points", 0)):
		return "claimable"
	return "upcoming"

func _sanitize_repair_pass(raw) -> Dictionary:
	var now := _pass_now()
	if typeof(raw) != TYPE_DICTIONARY:
		return _default_repair_pass(now)
	var max_pts := repair_pass_max_points()
	var raw_season = raw.get("season", 1)
	var season := maxi(1, int(raw_season)) if _is_number_value(raw_season) else 1
	var raw_points = raw.get("points", 0)
	var pts := clampi(int(raw_points), 0, max_pts) if _is_number_value(raw_points) else 0
	var raw_ends = raw.get("ends_at", 0.0)
	var ends := float(raw_ends) if _is_number_value(raw_ends) and float(raw_ends) > 0.0 else now + repair_pass_duration()
	var claimed: Array = []
	var raw_claimed = raw.get("claimed", [])
	if typeof(raw_claimed) == TYPE_ARRAY:
		for value in raw_claimed:
			if not _is_number_value(value):
				continue
			var tier_number := int(value)
			var tier_def := repair_pass_tier_def(tier_number)
			if tier_def.is_empty() or claimed.has(tier_number) or pts < int(tier_def.get("points", 0)):
				continue
			claimed.append(tier_number)
	claimed.sort()
	return {"season": season, "points": pts, "claimed": claimed, "ends_at": ends}

func refresh_repair_pass(now: float = -1.0) -> bool:
	var now_ts := _pass_now(now)
	if repair_pass.is_empty():
		repair_pass = _default_repair_pass(now_ts)
		return false
	var dur := repair_pass_duration()
	var ends := float(repair_pass.get("ends_at", 0.0))
	if ends <= 0.0:
		repair_pass["ends_at"] = now_ts + dur
		return false
	if now_ts < ends:
		return false
	repair_pass["season"] = maxi(1, int(repair_pass.get("season", 1))) + 1
	repair_pass["points"] = 0
	repair_pass["claimed"] = []
	repair_pass["ends_at"] = now_ts + dur
	return true

func repair_pass_remaining(now: float = -1.0) -> float:
	return maxf(0.0, float(repair_pass.get("ends_at", 0.0)) - _pass_now(now))

func repair_pass_time_left_text(now: float = -1.0) -> String:
	var s := int(ceil(repair_pass_remaining(now)))
	if s >= 86400:
		return "%d j %d h" % [s / 86400, (s % 86400) / 3600]
	if s >= 3600:
		return "%d h %02d min" % [s / 3600, (s % 3600) / 60]
	if s >= 60:
		return "%d min" % (s / 60)
	return "%d s" % s

func repair_pass_points_for_repair(customer_sat: float) -> int:
	var def := repair_pass_def()
	var gain := int(def.get("points_per_repair", 10))
	if customer_sat >= float(def.get("satisfied_threshold", 0.70)):
		gain += int(def.get("satisfied_bonus", 5))
	return gain

func add_repair_pass_points(amount: int, silent: bool = false) -> int:
	if amount <= 0:
		return 0
	refresh_repair_pass()
	var before := int(repair_pass.get("points", 0))
	var after := mini(repair_pass_max_points(), before + amount)
	if after == before:
		return 0
	repair_pass["points"] = after
	var newly_ready := false
	for def in repair_pass_tiers():
		var threshold := int(def.get("points", 0))
		var tier_number := int(def.get("tier", 0))
		if threshold > before and threshold <= after and not repair_pass_tier_claimed(tier_number):
			newly_ready = true
			break
	if not silent:
		if newly_ready:
			_toast("Passe de réparation : une récompense est prête (onglet Contrats).", "reward")
		_notify()
	return after - before

func repair_pass_reward_text(def: Dictionary) -> String:
	return "+%s · +%d rép. · +%d XP" % [fmt_money(float(def.get("money", 0.0))), int(round(float(def.get("rep", 0.0)))), int(def.get("xp", 0))]

func repair_pass_info(now: float = -1.0) -> Dictionary:
	var tiers := repair_pass_tiers()
	var pts := int(repair_pass.get("points", 0))
	var reached := 0
	var claimed_count := 0
	var claimable: Array = []
	var next_def: Dictionary = {}
	for def in tiers:
		var threshold := int(def.get("points", 0))
		var tier_number := int(def.get("tier", 0))
		if pts >= threshold:
			reached += 1
			if repair_pass_tier_claimed(tier_number):
				claimed_count += 1
			else:
				claimable.append(def)
		elif next_def.is_empty():
			next_def = def
	return {
		"season": int(repair_pass.get("season", 1)),
		"points": pts,
		"max_points": repair_pass_max_points(),
		"tier": reached,
		"tiers_total": tiers.size(),
		"claimed_count": claimed_count,
		"claimable": claimable,
		"next_tier": next_def,
		"remaining_seconds": repair_pass_remaining(now),
		"time_text": repair_pass_time_left_text(now),
	}

func claim_repair_pass_tier(tier_number: int) -> bool:
	refresh_repair_pass()
	var def := repair_pass_tier_def(tier_number)
	if def.is_empty():
		return false
	if int(repair_pass.get("points", 0)) < int(def.get("points", 0)) or repair_pass_tier_claimed(tier_number):
		return false
	var claimed: Array = repair_pass.get("claimed", [])
	claimed.append(tier_number)
	claimed.sort()
	repair_pass["claimed"] = claimed
	var money_reward := float(def.get("money", 0.0))
	var rep_reward := float(def.get("rep", 0.0))
	var xp_reward := int(def.get("xp", 0))
	_add_money_no_notify(money_reward)
	_add_rep_no_notify(rep_reward)
	_add_xp_no_notify(xp_reward)
	_toast("Passe de réparation · palier %d : +%s · +%d rép. · +%d XP" % [tier_number, fmt_money(money_reward), int(round(rep_reward)), xp_reward], "reward")
	_notify()
	return true

func _tick_repair_pass() -> void:
	if refresh_repair_pass():
		_toast("Nouveau passe de réparation gratuit : 7 jours, 15 paliers.", "info")
		_notify()

# ───────────────────────────── Opérations / avis / objectifs ─────────────────────────────

func _add_money_no_notify(amount: float) -> void:
	var before := money
	money = max(0.0, money + amount)
	# Revenu net du jour : écart réellement crédité, remis à zéro au changement de jour.
	var today := _today_number()
	if today != day_income_day:
		day_income_day = today
		day_income = 0.0
	day_income += money - before

func current_day_income() -> float:
	## Revenu net du jour affiché au HUD : remis à zéro dès que le jour calendaire change.
	var today := _today_number()
	if today != day_income_day:
		day_income_day = today
		day_income = 0.0
	return day_income

func _add_rep_no_notify(amount: float) -> void:
	reputation = clampf(reputation + amount, 0.0, MAX_REPUTATION)

func level_from_xp(total_xp: int) -> int:
	return clampi(1 + int(maxi(0, total_xp) / XP_PER_LEVEL), 1, PLAYER_LEVEL_MAX)

func player_level_speed_bonus() -> float:
	## Bonus permanent de vitesse de réparation : +2 % par niveau après le niveau 1, plafonné à +30 %.
	return minf(PLAYER_LEVEL_SPEED_MAX, float(maxi(0, level - 1)) * PLAYER_LEVEL_SPEED_STEP)

func player_level_is_maxed() -> bool:
	return level >= PLAYER_LEVEL_MAX

func xp_progress_in_level() -> int:
	if player_level_is_maxed():
		return XP_PER_LEVEL
	return maxi(0, xp) % XP_PER_LEVEL

func xp_remaining_in_level() -> int:
	return 0 if player_level_is_maxed() else XP_PER_LEVEL - xp_progress_in_level()

func _add_xp_no_notify(amount: int, notify_level: bool = true) -> void:
	if amount <= 0:
		return
	xp = mini(XP_FOR_MAX_LEVEL, xp + amount)
	var new_level := level_from_xp(xp)
	if new_level > level:
		level = new_level
		level_up.emit(level)
		if notify_level:
			var bonus_pct := int(round(player_level_speed_bonus() * 100.0))
			if player_level_is_maxed():
				_toast("Niveau maximum %d atteint ! Bonus permanent : +%d %% vitesse de réparation." % [level, bonus_pct], "reward")
			else:
				_toast("Niveau %d atteint ! Bonus permanent : +%d %% vitesse de réparation." % [level, bonus_pct], "reward")

func add_money(amount: float) -> void:
	if amount <= 0.0:
		return
	_add_money_no_notify(amount)
	_notify()

func add_reputation(amount: float) -> void:
	if amount == 0.0:
		return
	_add_rep_no_notify(amount)
	_notify()

func _start_market_event() -> void:
	var events := [
		{"id": "event_smartphone_rush", "category": "Smartphone", "label": "Rush smartphones"},
		{"id": "event_console_tournament", "category": "Console", "label": "Tournoi console"},
		{"id": "event_back_to_school", "category": "Tablette", "label": "Retour à l'école (tablettes)"},
		{"id": "event_business_refresh", "category": "PC", "label": "Renouvellement entreprises (PC)"},
	]
	var ev: Dictionary = events[rng.randi_range(0, events.size() - 1)]
	ops.active_market_event = ev.id
	ops.active_event_category = ev.category
	ops.market_event_remaining = MARKET_EVENT_DURATION
	_toast("Événement marché : %s — demande en hausse !" % ev.label, "info")
	_notify()

# ───────────────────────────── Contrôles qualité ─────────────────────────────

func quality_controls_def() -> Dictionary:
	var raw = c.get("quality_controls", {}) if not c.is_empty() else {}
	return raw if typeof(raw) == TYPE_DICTIONARY else {}

func quality_control_defs() -> Array:
	var raw = quality_controls_def().get("controls", [])
	return raw if typeof(raw) == TYPE_ARRAY else []

func quality_control_def(id: String) -> Dictionary:
	for raw in quality_control_defs():
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("id", "")) == id:
			return (raw as Dictionary).duplicate(true)
	return {}

func quality_label_def(label_id: String) -> Dictionary:
	for raw in quality_control_defs():
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("label_id", "")) == label_id:
			return (raw as Dictionary).duplicate(true)
	return {}

func _default_quality_control_state() -> Dictionary:
	return {"id": "", "reviews": 0, "good_reviews": 0, "warranties": 0, "lost_customers": 0}

func quality_control_instance(id: String) -> Dictionary:
	var state := _default_quality_control_state()
	state["id"] = id
	return state

func quality_active_control() -> Dictionary:
	var raw = ops.get("quality_control", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return _default_quality_control_state()
	var state: Dictionary = raw
	return state if not str(state.get("id", "")).is_empty() else _default_quality_control_state()

func quality_active_id() -> String:
	return str(quality_active_control().get("id", ""))

func quality_labels() -> Array:
	var raw = ops.get("quality_labels", [])
	return raw if typeof(raw) == TYPE_ARRAY else []

func quality_control_is_labeled(id: String) -> bool:
	var def := quality_control_def(id)
	if def.is_empty():
		return false
	return quality_labels().has(str(def.get("label_id", "")))

func quality_control_prereq_met(def: Dictionary) -> bool:
	var req_id := str(def.get("requires", ""))
	return req_id == "" or quality_control_is_labeled(req_id)

func quality_control_reward_text(def: Dictionary) -> String:
	return "+%s · +%d rép. · +%d XP" % [fmt_money(float(def.get("money", 0.0))), int(round(float(def.get("rep", 0.0)))), int(def.get("xp", 0))]

func quality_control_label_text(def: Dictionary) -> String:
	return "Label permanent : %s" % str(def.get("label_name", ""))

func quality_good_review_threshold() -> float:
	## Seuil des avis exigeants dérivé des objectifs du contenu (0 si aucun).
	for raw_def in quality_control_defs():
		if typeof(raw_def) != TYPE_DICTIONARY:
			continue
		var objectives = (raw_def as Dictionary).get("objectives", [])
		if typeof(objectives) != TYPE_ARRAY:
			continue
		for raw_obj in objectives:
			if typeof(raw_obj) == TYPE_DICTIONARY and float((raw_obj as Dictionary).get("min_rating", 0.0)) > 0.0:
				return float((raw_obj as Dictionary).get("min_rating", 0.0))
	return 0.0

func quality_control_objective_current(objective: Dictionary, state: Dictionary) -> int:
	match str(objective.get("metric", "")):
		"reviews":
			if float(objective.get("min_rating", 0.0)) > 0.0:
				return int(state.get("good_reviews", 0))
			return int(state.get("reviews", 0))
		"warranties":
			return int(state.get("warranties", 0))
		"lost_customers":
			return int(state.get("lost_customers", 0))
	return 0

func quality_objective_text(objective: Dictionary, current: int) -> String:
	var label := str(objective.get("label", str(objective.get("metric", ""))))
	var target := maxi(0, int(objective.get("target", 0)))
	if str(objective.get("mode", "at_least")) == "at_most":
		return "%s : %d (max %d)" % [label, current, target]
	return "%s : %d/%d" % [label, mini(current, target), target]

func quality_objective_requirement_text(objective: Dictionary) -> String:
	var label := str(objective.get("label", str(objective.get("metric", ""))))
	var target := maxi(0, int(objective.get("target", 0)))
	if str(objective.get("mode", "at_least")) == "at_most":
		return "%s : max %d" % [label, target]
	return "%s : %d requis" % [label, target]

func quality_control_objectives_text(def: Dictionary) -> String:
	var parts: Array = []
	if typeof(def.get("objectives", [])) != TYPE_ARRAY:
		return ""
	for raw_obj_req in def.get("objectives", []):
		if typeof(raw_obj_req) != TYPE_DICTIONARY:
			continue
		parts.append(quality_objective_requirement_text(raw_obj_req))
	return " · ".join(parts)

func quality_control_state() -> Dictionary:
	var state := quality_active_control()
	var id := str(state.get("id", ""))
	var def := quality_control_def(id)
	if def.is_empty():
		return {
			"active": false, "id": "", "def": {}, "status": "none", "objectives": [],
			"summary": "", "met_count": 0, "total": 0,
		}
	var objectives: Array = []
	var texts: Array = []
	var met_count := 0
	var all_met := true
	var any_failed := false
	if typeof(def.get("objectives", [])) == TYPE_ARRAY:
		for raw in def.get("objectives", []):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var objective: Dictionary = raw
			var mode := str(objective.get("mode", "at_least"))
			var target := maxi(0, int(objective.get("target", 0)))
			var current := quality_control_objective_current(objective, state)
			var met := current <= target if mode == "at_most" else current >= target
			var failed := mode == "at_most" and current > target
			if met:
				met_count += 1
			else:
				all_met = false
			if failed:
				any_failed = true
			var txt := quality_objective_text(objective, current)
			texts.append(txt)
			objectives.append({
				"label": str(objective.get("label", "")), "metric": str(objective.get("metric", "")),
				"mode": mode, "target": target, "min_rating": float(objective.get("min_rating", 0.0)),
				"current": current, "met": met, "failed": failed, "text": txt,
			})
	var status := "in_progress"
	if any_failed:
		status = "failed"
	elif all_met:
		status = "ready"
	return {
		"active": true, "id": id, "def": def, "status": status, "objectives": objectives,
		"summary": " · ".join(texts), "met_count": met_count, "total": objectives.size(),
	}

func start_quality_control(id: String) -> bool:
	var def := quality_control_def(id)
	if def.is_empty():
		return false
	if quality_active_id() != "":
		_toast("Un seul contrôle qualité à la fois.", "warning")
		return false
	if quality_control_is_labeled(id):
		_toast("Contrôle qualité déjà validé : %s." % str(def.get("name", "")), "warning")
		return false
	if not quality_control_prereq_met(def):
		var req_def := quality_control_def(str(def.get("requires", "")))
		_toast("Terminez d'abord : %s." % str(req_def.get("name", "contrôle précédent")), "warning")
		return false
	ops["quality_control"] = quality_control_instance(id)
	_notify()
	_toast("Contrôle qualité démarré : %s." % str(def.get("name", "")), "info")
	return true

func abandon_quality_control() -> bool:
	var id := quality_active_id()
	if id == "":
		return false
	var def := quality_control_def(id)
	ops["quality_control"] = _default_quality_control_state()
	_notify()
	_toast("Contrôle qualité abandonné : %s." % str(def.get("name", "")), "info")
	return true

func claim_quality_control() -> bool:
	var info := quality_control_state()
	if not bool(info.get("active", false)) or str(info.get("status", "")) != "ready":
		return false
	var def: Dictionary = info.def
	var label_id := str(def.get("label_id", ""))
	if label_id == "":
		return false
	var labels: Array = quality_labels().duplicate()
	if labels.has(label_id):
		return false
	labels.append(label_id)
	# Ordre canonique des labels (ordre des contrôles).
	var ordered: Array = []
	for raw in quality_control_defs():
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var lid := str((raw as Dictionary).get("label_id", ""))
		if labels.has(lid):
			ordered.append(lid)
	ops["quality_labels"] = ordered
	var reward_money := maxf(0.0, float(def.get("money", 0.0)))
	var reward_rep := maxf(0.0, float(def.get("rep", 0.0)))
	var reward_xp := maxi(0, int(def.get("xp", 0)))
	_add_money_no_notify(reward_money)
	_add_rep_no_notify(reward_rep)
	if reward_xp > 0:
		_add_xp_no_notify(reward_xp)
	ops["quality_control"] = _default_quality_control_state()
	_toast("Contrôle qualité validé : %s · %s · Label permanent débloqué : %s" % [str(def.get("name", "")), quality_control_reward_text(def), str(def.get("label_name", ""))], "reward")
	_notify()
	return true

func _after_quality_control_event(before_status: String) -> void:
	var info := quality_control_state()
	var after_status := str(info.get("status", ""))
	if after_status == before_status:
		return
	var title := str(info.get("def", {}).get("name", "Contrôle qualité"))
	if after_status == "ready":
		_toast("Contrôle qualité prêt : %s · récompense à récupérer dans l'onglet Contrats." % title, "reward")
	elif after_status == "failed":
		_toast("Contrôle qualité échoué : %s · objectif dépassé." % title, "warning")

func _report_quality_control_review(rating: float) -> void:
	if quality_active_id() == "":
		return
	var before_status := str(quality_control_state().get("status", ""))
	var state := quality_active_control()
	state["reviews"] = int(state.get("reviews", 0)) + 1
	var good_threshold := quality_good_review_threshold()
	if good_threshold > 0.0 and rating >= good_threshold:
		state["good_reviews"] = int(state.get("good_reviews", 0)) + 1
	ops["quality_control"] = state
	_after_quality_control_event(before_status)

func _report_quality_control_warranty() -> void:
	if quality_active_id() == "":
		return
	var before_status := str(quality_control_state().get("status", ""))
	var state := quality_active_control()
	state["warranties"] = int(state.get("warranties", 0)) + 1
	ops["quality_control"] = state
	_after_quality_control_event(before_status)

func _report_quality_control_lost_customer() -> void:
	if quality_active_id() == "":
		return
	var before_status := str(quality_control_state().get("status", ""))
	var state := quality_active_control()
	state["lost_customers"] = int(state.get("lost_customers", 0)) + 1
	ops["quality_control"] = state
	_after_quality_control_event(before_status)

func _sanitize_loaded_quality_controls(saved_ops: Dictionary) -> bool:
	## Reconstruit l'état des contrôles qualité depuis une sauvegarde. Une
	## ancienne sauvegarde sans ces clés part des valeurs par défaut sans
	## réécriture ; les champs mal typés, inconnus ou incohérents sont nettoyés
	## et signalent une réécriture saine au prochain boot.
	var changed := false
	var clean := _default_quality_control_state()
	var raw = saved_ops.get("quality_control", null)
	if raw == null:
		if saved_ops.has("quality_control"):
			changed = true
	elif typeof(raw) != TYPE_DICTIONARY:
		changed = true
	else:
		var raw_state: Dictionary = raw
		var raw_id = raw_state.get("id", "")
		if typeof(raw_id) == TYPE_STRING and (str(raw_id) == "" or not quality_control_def(str(raw_id)).is_empty()):
			clean["id"] = str(raw_id)
		else:
			changed = true
		for key in ["reviews", "good_reviews", "warranties", "lost_customers"]:
			var rv = raw_state.get(key, 0)
			if not _is_number_value(rv):
				changed = true
				clean[key] = 0
				continue
			var iv := int(rv)
			if iv < 0 or float(iv) != float(rv):
				changed = true
			clean[key] = maxi(0, iv)
		if int(clean["good_reviews"]) > int(clean["reviews"]):
			changed = true
			clean["good_reviews"] = int(clean["reviews"])
		if str(clean["id"]) == "":
			if int(clean["reviews"]) != 0 or int(clean["good_reviews"]) != 0 or int(clean["warranties"]) != 0 or int(clean["lost_customers"]) != 0:
				changed = true
			clean = _default_quality_control_state()
	ops["quality_control"] = clean
	var labels: Array = []
	var raw_labels = saved_ops.get("quality_labels", null)
	if raw_labels == null:
		if saved_ops.has("quality_labels"):
			changed = true
	elif typeof(raw_labels) != TYPE_ARRAY:
		changed = true
	else:
		for raw_label in raw_labels:
			if typeof(raw_label) != TYPE_STRING:
				changed = true
				continue
			var lid := str(raw_label)
			if quality_label_def(lid).is_empty() or labels.has(lid):
				changed = true
				continue
			labels.append(lid)
		var ordered: Array = []
		for raw_def in quality_control_defs():
			if typeof(raw_def) != TYPE_DICTIONARY:
				continue
			var def: Dictionary = raw_def
			var lid := str(def.get("label_id", ""))
			if not labels.has(lid):
				continue
			var req_def := quality_control_def(str(def.get("requires", "")))
			if str(def.get("requires", "")) == "" or ordered.has(str(req_def.get("label_id", ""))):
				ordered.append(lid)
			else:
				changed = true
		if ordered != labels:
			changed = true
		labels = ordered
	ops["quality_labels"] = labels
	if str(clean["id"]) != "":
		var active_def := quality_control_def(str(clean["id"]))
		if labels.has(str(active_def.get("label_id", ""))):
			ops["quality_control"] = _default_quality_control_state()
			changed = true
	return changed

# ───────────────────────────── Missions locales (pioche) ─────────────────────────────

func local_missions_def() -> Dictionary:
	var raw = c.get("local_missions", {}) if not c.is_empty() else {}
	return raw if typeof(raw) == TYPE_DICTIONARY else {}

func local_mission_types() -> Array:
	return LOCAL_MISSION_TYPES.duplicate()

func local_mission_templates() -> Array:
	var raw = local_missions_def().get("templates", [])
	return raw if typeof(raw) == TYPE_ARRAY else []

func local_mission_template(template_id: String) -> Dictionary:
	for raw in local_mission_templates():
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("id", "")) == template_id:
			return (raw as Dictionary).duplicate(true)
	return {}

func local_missions_bonus_step() -> int:
	return maxi(1, int(local_missions_def().get("successes_per_bonus", 3)))

func local_missions_bonus_money() -> float:
	return maxf(0.0, float(local_missions_def().get("bonus_money", 300.0)))

func local_missions_bonus_rep() -> float:
	return maxf(0.0, float(local_missions_def().get("bonus_rep", 40.0)))

func local_missions_bonus_xp() -> int:
	return maxi(0, int(local_missions_def().get("bonus_xp", 50)))

func local_mission_type_label(type_id: String) -> String:
	var labels = local_missions_def().get("type_labels", {})
	if typeof(labels) == TYPE_DICTIONARY:
		return str((labels as Dictionary).get(type_id, type_id.to_upper()))
	return type_id.to_upper()

func local_mission_starter() -> Dictionary:
	var template := local_mission_template(str(local_missions_def().get("starter_id", "mission_starter_repairs")))
	if template.is_empty():
		var templates := local_mission_templates()
		if not templates.is_empty() and typeof(templates[0]) == TYPE_DICTIONARY:
			template = (templates[0] as Dictionary).duplicate(true)
	if template.is_empty():
		template = {
			"id": "mission_starter_repairs", "type": "repairs",
			"title": "Réparer 5 appareils", "description": "Terminez 5 réparations pour lancer l'activité.",
			"target": 5, "money": OBJECTIVE_REWARD_MONEY, "rep": OBJECTIVE_REWARD_REP,
			"xp": 0, "duration": OBJECTIVE_DURATION,
		}
	return template

func _mission_instance(template: Dictionary) -> Dictionary:
	var m: Dictionary = template.duplicate(true)
	m["id"] = str(m.get("id", "mission_starter_repairs"))
	m["type"] = str(m.get("type", "repairs"))
	m["title"] = str(m.get("title", "Mission locale"))
	m["description"] = str(m.get("description", ""))
	m["target"] = maxi(1, int(m.get("target", 1)))
	m["progress"] = 0
	m["money"] = maxf(0.0, float(m.get("money", OBJECTIVE_REWARD_MONEY)))
	m["rep"] = maxf(0.0, float(m.get("rep", OBJECTIVE_REWARD_REP)))
	m["xp"] = maxi(0, int(m.get("xp", 0)))
	var duration := maxf(1.0, float(m.get("duration", OBJECTIVE_DURATION)))
	m["duration"] = duration
	m["remaining"] = duration
	return m

func local_mission_template_ids(exclude_id: String = "") -> Array:
	var ids: Array = []
	for raw in local_mission_templates():
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var tid := str((raw as Dictionary).get("id", ""))
		if tid == "" or tid == exclude_id or ids.has(tid):
			continue
		ids.append(tid)
	return ids

func _shuffled_mission_ids(exclude_id: String = "") -> Array:
	var ids := local_mission_template_ids(exclude_id)
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := str(ids[i])
		ids[i] = ids[j]
		ids[j] = tmp
	return ids

func _setup_fresh_missions() -> void:
	var starter := _mission_instance(local_mission_starter())
	ops["mission_current"] = starter
	ops["mission_deck"] = _shuffled_mission_ids(str(starter.get("id", "")))
	ops["mission_successes"] = 0
	ops["mission_total"] = 0
	ops["mission_bonus_count"] = 0
	ops["mission_last"] = {}
	_mirror_mission_fields()

func _mirror_mission_fields() -> void:
	## Miroirs hérités de l'ancien objectif unique : dérivés de mission_current
	## pour la compatibilité des sauvegardes et des lecteurs existants. La source
	## de vérité reste mission_current.
	var mission := local_mission_current()
	if mission.is_empty():
		return
	ops["objective_target"] = int(mission.get("target", 1))
	ops["objective_progress"] = int(mission.get("progress", 0))
	ops["objective_remaining"] = float(mission.get("remaining", OBJECTIVE_DURATION))

func local_mission_current() -> Dictionary:
	var raw = ops.get("mission_current", {})
	return raw if typeof(raw) == TYPE_DICTIONARY else {}

func local_mission_last() -> Dictionary:
	var raw = ops.get("mission_last", {})
	return raw if typeof(raw) == TYPE_DICTIONARY else {}

func local_mission_successes() -> int:
	return int(ops.get("mission_successes", 0))

func local_mission_bonus_progress() -> int:
	return clampi(local_mission_successes(), 0, local_missions_bonus_step() - 1)

func local_mission_total_completed() -> int:
	return int(ops.get("mission_total", 0))

func local_mission_bonus_count() -> int:
	return int(ops.get("mission_bonus_count", 0))

func local_mission_deck_size() -> int:
	var raw = ops.get("mission_deck", [])
	return (raw as Array).size() if typeof(raw) == TYPE_ARRAY else 0

func local_mission_remaining() -> float:
	var mission := local_mission_current()
	if not mission.is_empty():
		return maxf(0.0, float(mission.get("remaining", 0.0)))
	return maxf(0.0, float(ops.get("objective_remaining", OBJECTIVE_DURATION)))

func _set_current_local_mission(mission: Dictionary) -> void:
	ops["mission_current"] = mission
	_mirror_mission_fields()

func _mission_from_template(template_id: String) -> Dictionary:
	var template := local_mission_template(template_id)
	return _mission_instance(template) if not template.is_empty() else {}

func _draw_local_mission() -> Dictionary:
	## Pioche la mission suivante sans remettre l'actuelle ; recharge la pioche
	## mélangée quand elle est vide, en évitant la répétition immédiate.
	var current_id := str(local_mission_current().get("id", ""))
	var raw_deck = ops.get("mission_deck", [])
	var deck: Array = (raw_deck as Array).duplicate() if typeof(raw_deck) == TYPE_ARRAY else []
	var template: Dictionary = {}
	var attempts := 0
	while template.is_empty() and attempts < 64:
		attempts += 1
		if deck.is_empty():
			var exclude_id := current_id if attempts == 1 else ""
			deck = _shuffled_mission_ids(exclude_id)
			if deck.is_empty():
				deck = _shuffled_mission_ids("")
			if deck.is_empty():
				break
		var tid := str(deck.pop_back())
		template = local_mission_template(tid)
	if template.is_empty():
		template = local_mission_starter()
	var mission := _mission_instance(template)
	ops["mission_deck"] = deck
	ops["mission_current"] = mission
	_mirror_mission_fields()
	return mission

func _advance_local_mission(amount: int = 1) -> void:
	var mission := local_mission_current()
	if mission.is_empty():
		return
	var target := maxi(1, int(mission.get("target", 1)))
	var progress := clampi(int(mission.get("progress", 0)) + maxi(0, amount), 0, target)
	mission["progress"] = progress
	ops["mission_current"] = mission
	_mirror_mission_fields()
	if progress >= target:
		_complete_objective()

func _reset_local_mission_progress() -> void:
	var mission := local_mission_current()
	if mission.is_empty() or int(mission.get("progress", 0)) == 0:
		return
	mission["progress"] = 0
	ops["mission_current"] = mission
	_mirror_mission_fields()

func _advance_local_mission_for_repair(device: Dictionary, rating: float, warranty_triggered: bool) -> void:
	var mission := local_mission_current()
	if mission.is_empty():
		return
	match str(mission.get("type", "repairs")):
		"repairs":
			_advance_local_mission(1)
		"category":
			if str(device.get("category", "")) == str(mission.get("category", "")):
				_advance_local_mission(1)
		"min_rating":
			if rating >= float(mission.get("min_rating", 4.0)):
				_advance_local_mission(1)
		"no_warranty_streak":
			if warranty_triggered:
				_reset_local_mission_progress()
			else:
				_advance_local_mission(1)
		_:
			pass

func _advance_local_mission_for_equipment(amount: int = 1) -> void:
	var mission := local_mission_current()
	if mission.is_empty() or str(mission.get("type", "")) != "equipment":
		return
	_advance_local_mission(amount)

func _mission_safe_int(value, fallback: int = 0) -> int:
	return int(value) if (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) else fallback

func _mission_safe_float(value, fallback: float = 0.0) -> float:
	return float(value) if (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) else fallback

func _sanitize_loaded_missions(saved_ops: Dictionary) -> bool:
	## Reconstruit l'état de la pioche depuis une sauvegarde. Une ancienne
	## sauvegarde à objectif unique migre sa cible, sa progression et son temps
	## restant vers la première mission de réparations. Renvoie true si l'état
	## chargé a été migré ou nettoyé (réécriture saine au prochain boot).
	var changed := false
	var step := local_missions_bonus_step()
	var current: Dictionary = {}
	var raw_current = saved_ops.get("mission_current", null)
	if typeof(raw_current) == TYPE_DICTIONARY:
		var raw_mission: Dictionary = raw_current
		if LOCAL_MISSION_TYPES.has(str(raw_mission.get("type", ""))):
			var template := local_mission_template(str(raw_mission.get("id", "")))
			if not template.is_empty():
				current = _mission_instance(template)
				if not _local_mission_has_required_fields(current):
					current = {}
				else:
					# La cible sauvegardée est conservée (une migration d'ancien objectif
					# peut avoir une cible personnalisée, par exemple 7).
					var raw_target = raw_mission.get("target", int(current.target))
					var target := clampi(_mission_safe_int(raw_target, int(current.target)), 1, 999)
					if target != _mission_safe_int(raw_target, -1):
						changed = true
					current["target"] = target
					var raw_progress = raw_mission.get("progress", 0)
					var progress := clampi(_mission_safe_int(raw_progress, 0), 0, target)
					if progress != _mission_safe_int(raw_progress, -1):
						changed = true
					current["progress"] = progress
					var raw_remaining = raw_mission.get("remaining", float(current.duration))
					var remaining := clampf(_mission_safe_float(raw_remaining, float(current.duration)), 0.0, 86400.0)
					if absf(remaining - _mission_safe_float(raw_remaining, -1.0)) > 0.001:
						changed = true
					current["remaining"] = remaining
	if current.is_empty():
		changed = true
		var has_legacy := saved_ops.has("objective_target") or saved_ops.has("objective_progress") or saved_ops.has("objective_remaining")
		current = _mission_instance(local_mission_starter())
		if has_legacy:
			var legacy_target := _mission_safe_int(saved_ops.get("objective_target", 0), 0)
			var legacy_progress := _mission_safe_int(saved_ops.get("objective_progress", 0), 0)
			var legacy_remaining := _mission_safe_float(saved_ops.get("objective_remaining", OBJECTIVE_DURATION), OBJECTIVE_DURATION)
			current["target"] = clampi(legacy_target if legacy_target > 0 else 5, 1, 999)
			current["progress"] = clampi(legacy_progress, 0, int(current.target))
			current["remaining"] = clampf(legacy_remaining if legacy_remaining > 0.0 else float(current.duration), 0.0, 86400.0)
	ops["mission_current"] = current
	var current_id := str(current.get("id", ""))
	var raw_deck = saved_ops.get("mission_deck", null)
	var deck: Array = []
	var rebuild_deck := typeof(raw_deck) != TYPE_ARRAY
	if not rebuild_deck:
		var raw_deck_arr: Array = raw_deck
		for raw_id in raw_deck_arr:
			if typeof(raw_id) != TYPE_STRING:
				changed = true
				continue
			var tid := str(raw_id)
			if tid == "" or tid == current_id or local_mission_template(tid).is_empty() or deck.has(tid):
				changed = true
				continue
			deck.append(tid)
		if deck.is_empty() and not raw_deck_arr.is_empty():
			rebuild_deck = true
	if rebuild_deck:
		deck = _shuffled_mission_ids(current_id)
		if not current_id.is_empty():
			changed = true
	ops["mission_deck"] = deck
	var raw_successes = saved_ops.get("mission_successes", 0)
	if typeof(raw_successes) != TYPE_INT and typeof(raw_successes) != TYPE_FLOAT:
		changed = true
	var successes := _mission_safe_int(raw_successes, 0)
	if successes < 0 or successes >= step:
		changed = true
		successes = 0
	ops["mission_successes"] = successes
	var raw_total = saved_ops.get("mission_total", 0)
	var total_count := _mission_safe_int(raw_total, 0)
	if (typeof(raw_total) != TYPE_INT and typeof(raw_total) != TYPE_FLOAT) or total_count < 0:
		changed = true
	ops["mission_total"] = maxi(0, total_count)
	var raw_bonus_count = saved_ops.get("mission_bonus_count", 0)
	var bonus_count := _mission_safe_int(raw_bonus_count, 0)
	if (typeof(raw_bonus_count) != TYPE_INT and typeof(raw_bonus_count) != TYPE_FLOAT) or bonus_count < 0:
		changed = true
	ops["mission_bonus_count"] = maxi(0, bonus_count)
	var raw_last = saved_ops.get("mission_last", {})
	if typeof(raw_last) == TYPE_DICTIONARY:
		ops["mission_last"] = (raw_last as Dictionary).duplicate(true)
	else:
		ops["mission_last"] = {}
		if raw_last != null:
			changed = true
	var raw_cycle = saved_ops.get("objective_cycle", 0)
	var cycle_count := _mission_safe_int(raw_cycle, 0)
	if (typeof(raw_cycle) != TYPE_INT and typeof(raw_cycle) != TYPE_FLOAT) or cycle_count < 0:
		changed = true
	ops["objective_cycle"] = maxi(0, cycle_count)
	_mirror_mission_fields()
	return changed

func _local_mission_has_required_fields(mission: Dictionary) -> bool:
	var mtype := str(mission.get("type", ""))
	if not LOCAL_MISSION_TYPES.has(mtype):
		return false
	if mtype == "category" and str(mission.get("category", "")) == "":
		return false
	if mtype == "min_rating" and float(mission.get("min_rating", 0.0)) <= 0.0:
		return false
	return true

func _complete_objective() -> void:
	## Réussite de la mission en cours : récompense de la carte, bonus toutes
	## les N réussites (3 par défaut), puis pioche de la mission suivante.
	var mission := local_mission_current()
	if mission.is_empty():
		mission = _mission_instance(local_mission_starter())
	var step := local_missions_bonus_step()
	var reward_money := maxf(0.0, float(mission.get("money", OBJECTIVE_REWARD_MONEY)))
	var reward_rep := maxf(0.0, float(mission.get("rep", OBJECTIVE_REWARD_REP)))
	var reward_xp := maxi(0, int(mission.get("xp", 0)))
	var mission_title := str(mission.get("title", "Mission locale"))
	ops["objective_cycle"] = int(ops.objective_cycle) + 1
	ops["mission_total"] = int(ops.get("mission_total", 0)) + 1
	var successes := int(ops.get("mission_successes", 0)) + 1
	var bonus_triggered := successes >= step
	var bonus_money := local_missions_bonus_money() if bonus_triggered else 0.0
	var bonus_rep := local_missions_bonus_rep() if bonus_triggered else 0.0
	var bonus_xp := local_missions_bonus_xp() if bonus_triggered else 0
	if bonus_triggered:
		successes = 0
		ops["mission_bonus_count"] = int(ops.get("mission_bonus_count", 0)) + 1
	ops["mission_successes"] = successes
	ops["mission_last"] = {
		"title": mission_title, "description": str(mission.get("description", "")), "type": str(mission.get("type", "")),
		"target": maxi(1, int(mission.get("target", 1))),
		"money": reward_money, "rep": reward_rep, "xp": reward_xp,
		"bonus": bonus_triggered, "bonus_money": bonus_money, "bonus_rep": bonus_rep, "bonus_xp": bonus_xp,
	}
	_add_money_no_notify(reward_money + bonus_money)
	_add_rep_no_notify(reward_rep + bonus_rep)
	if reward_xp + bonus_xp > 0:
		_add_xp_no_notify(reward_xp + bonus_xp)
	var base_txt := "+%s · +%d rép." % [fmt_money(reward_money), int(reward_rep)]
	if reward_xp > 0:
		base_txt += " · +%d XP" % reward_xp
	if bonus_triggered:
		_toast("Mission accomplie : %s · %s · Bonus %d réussites : +%s · +%d rép. · +%d XP" % [mission_title, base_txt, step, fmt_money(bonus_money), int(bonus_rep), bonus_xp], "reward")
	else:
		_toast("Mission accomplie : %s · %s" % [mission_title, base_txt], "reward")
	_draw_local_mission()

func _resolve_warranty() -> void:
	if int(ops.pending_warranty) <= 0:
		return
	ops.pending_warranty = int(ops.pending_warranty) - 1
	ops.warranty_claims = int(ops.warranty_claims) + 1
	ops.satisfaction = clampf(float(ops.satisfaction) - 0.06, 0.0, 1.0)
	_add_rep_no_notify(-6.0)
	ops.warranty_timer = 45.0 if int(ops.pending_warranty) > 0 else 0.0
	# Le compteur des contrôles qualité est incrémenté au déclenchement de la
	# garantie (dans _report_repair_operations), pas à sa résolution différée.
	_toast("Retour sous garantie : -6 réputation.", "warning")
	_notify()

func clamp_segment_stats(cust: Dictionary) -> Dictionary:
	## Borne les statistiques de segment (spawn, chargement et récompense) aux plafonds.
	cust["patience_mult"] = maxf(0.1, float(cust.get("patience_mult", 1.0)))
	cust["budget"] = clampf(float(cust.get("budget", 1.0)), 0.1, MAX_SEGMENT_BUDGET)
	
	cust["rep_mult"] = clampf(float(cust.get("rep_mult", 1.0)), 0.1, MAX_SEGMENT_REP_MULT)
	return cust

func quality_factor(quality_mod: float) -> float:
	## Facteur borné 0..1 : 0 pour quality_mod ≤ 0,7, 1 pour quality_mod ≥ 2,0.
	return clampf((quality_mod - QUALITY_FACTOR_MIN) / (QUALITY_FACTOR_MAX - QUALITY_FACTOR_MIN), 0.0, 1.0)

func quality_rep_multiplier(quality_mod: float) -> float:
	## Effet plafonné de la qualité sur la réputation gagnée (×0,8 à ×1,25).
	return lerpf(QUALITY_REP_MIN, QUALITY_REP_MAX, quality_factor(quality_mod))

func _report_repair_operations(device: Dictionary, quality_mod: float, customer_sat: float, device_id: String) -> void:
	ops.successful_repairs = int(ops.successful_repairs) + 1
	var qf := quality_factor(quality_mod)
	var normalized := clampf(0.45 + qf * 0.55, 0.0, 1.0)
	ops.quality_score = lerpf(float(ops.quality_score), normalized, 0.08)
	var sat := clampf(customer_sat + total_satisfaction_bonus() + parts_policy_satisfaction_delta(), 0.0, 1.0)
	var rating := clampf(RATING_BASE + RATING_QUALITY_WEIGHT * qf + RATING_PATIENCE_WEIGHT * sat, 1.0, 5.0)
	var tone := "La réparation a pris trop de temps, je reste déçu."
	if rating >= 4.5:
		tone = "Excellent travail, je recommande vivement cet atelier."
	elif rating >= 3.5:
		tone = "Réparation correcte et accueil agréable."
	var rating_label := fmt_num(rating, 1) + "/5"
	ops.last_review_rating = rating_label
	ops.last_review_text = tone
	ops.review_history.push_front({"rating": rating, "text": tone, "category": device.category, "device_id": device_id})
	if ops.review_history.size() > 30:
		ops.review_history.resize(30)
	var prev_reviews := int(ops.reviews_received)
	ops.average_rating = rating if prev_reviews <= 0 else (float(ops.average_rating) * prev_reviews + rating) / (prev_reviews + 1)
	ops.reviews_received = prev_reviews + 1
	ops.satisfaction = clampf(lerpf(float(ops.satisfaction), rating / 5.0, 0.12), 0.0, 1.0)
	var warranty_triggered := rating < parts_policy_warranty_threshold()
	if rating >= 4.2:
		ops.word_of_mouth_count = int(ops.word_of_mouth_count) + 1
		ops.word_of_mouth_remaining = 90.0
	# La garantie se déclenche sous le seuil du profil de pièces (Standard : 3,4 ;
	# Économique : 3,7 ; Premium : 3,1). La qualité est plafonnée, la patience reste décisive.
	if warranty_triggered:
		ops.pending_warranty = int(ops.pending_warranty) + 1
		if float(ops.warranty_timer) <= 0.0:
			ops.warranty_timer = 45.0
		_report_quality_control_warranty()
	elif rating >= 4.5:
		_add_rep_no_notify(1.5)
	if rating < 3.3:
		_add_rep_no_notify(-2.5)
	review_added.emit("%s · %s" % [rating_label, tone], rating)
	_toast("Avis client : %s/5 · %s" % [fmt_num(rating, 1), tone], "success" if rating >= 4.3 else ("warning" if rating < 3.2 else "info"))
	_report_quality_control_review(rating)
	_advance_local_mission_for_repair(device, rating, warranty_triggered)

func _tick_operations(delta: float) -> void:
	var changed := false
	if float(ops.word_of_mouth_remaining) > 0.0:
		ops.word_of_mouth_remaining = max(0.0, float(ops.word_of_mouth_remaining) - delta)
		if float(ops.word_of_mouth_remaining) <= 0.0:
			ops.word_of_mouth_count = 0
			changed = true
	if float(ops.market_event_remaining) > 0.0:
		ops.market_event_remaining = max(0.0, float(ops.market_event_remaining) - delta)
		if float(ops.market_event_remaining) <= 0.0:
			ops.active_market_event = ""
			ops.active_event_category = ""
			changed = true
	else:
		ops.event_timer = float(ops.event_timer) + delta
		if float(ops.event_timer) >= MARKET_EVENT_INTERVAL:
			ops.event_timer = 0.0
			_start_market_event()
	if int(ops.pending_warranty) > 0:
		ops.warranty_timer = float(ops.warranty_timer) - delta
		if float(ops.warranty_timer) <= 0.0:
			_resolve_warranty()
	# Minuterie de la mission locale en cours (source : mission_current) : à
	# l'expiration, la carte suivante est piochée sans récompense ni bonus.
	var cur_mission := local_mission_current()
	var remaining := maxf(0.0, local_mission_remaining() - delta)
	if not cur_mission.is_empty():
		cur_mission["remaining"] = remaining
		ops["mission_current"] = cur_mission
		ops["objective_remaining"] = remaining
	if remaining <= 0.0:
		_draw_local_mission()
		changed = true
	if changed:
		_notify()

func objective_time_left() -> float:
	return local_mission_remaining()

# ───────────────────────────── Clients : places & apparition ─────────────────────────────

func customer_by_id(id: String) -> Dictionary:
	for cust in customers:
		if cust.get("id", "") == id:
			return cust
	return {}

func seat_occupancy() -> int:
	var n := 0
	for cust in customers:
		if str(cust.get("place", {}).get("kind", "")) == "seat":
			n += 1
	return n

func queue_occupancy() -> int:
	var n := 0
	for cust in customers:
		if str(cust.get("place", {}).get("kind", "")) == "queue":
			n += 1
	return n

func free_seats() -> int:
	return maxi(0, active_seats() - seat_occupancy())

func free_queue_spots() -> int:
	return maxi(0, QUEUE_SPOTS - queue_occupancy())

func has_customer_capacity() -> bool:
	return free_seats() > 0 or free_queue_spots() > 0

func _place_key(kind: String, index: int) -> String:
	return "%s:%d" % [kind, index]

func _used_places() -> Dictionary:
	var used: Dictionary = {}
	for cust in customers:
		var p: Dictionary = cust.get("place", {})
		var kind := str(p.get("kind", ""))
		if kind == "seat" or kind == "queue":
			used[_place_key(kind, int(p.get("index", -1)))] = true
	return used

func _first_free(kind: String, limit: int, used: Dictionary) -> int:
	for i in limit:
		if not used.has(_place_key(kind, i)):
			return i
	return -1

func _free_place(used: Dictionary) -> Dictionary:
	var seat := _first_free("seat", active_seats(), used)
	if seat >= 0:
		return {"kind": "seat", "index": seat}
	var queue := _first_free("queue", QUEUE_SPOTS, used)
	if queue >= 0:
		return {"kind": "queue", "index": queue}
	return {}

func _reserve_place() -> Dictionary:
	return _free_place(_used_places())

func _normalize_customer_places() -> void:
	var used: Dictionary = {}
	for cust in customers:
		var p: Dictionary = cust.get("place", {})
		var kind := str(p.get("kind", ""))
		var idx := int(p.get("index", -1))
		var limit := active_seats() if kind == "seat" else (QUEUE_SPOTS if kind == "queue" else 0)
		var key := _place_key(kind, idx)
		if limit <= 0 or idx < 0 or idx >= limit or used.has(key):
			var np := _free_place(used)
			if np.is_empty():
				# Solution de repli : partage d'une place (jamais bloquant).
				np = {"kind": "queue", "index": 0}
			cust["place"] = np
			p = np
			kind = str(p.kind)
			idx = int(p.index)
			key = _place_key(kind, idx)
		used[key] = true
	_promote_queue_customers()

func _promote_queue_customers() -> void:
	## Comme dans Unity (ClientVisual.TryTakeFreeSeat) : un client debout prend
	## le premier siège libre dès qu'une place se libère.
	var used: Dictionary = {}
	for cust in customers:
		var place: Dictionary = cust.get("place", {})
		if str(place.get("kind", "")) == "seat":
			used[_place_key("seat", int(place.get("index", -1)))] = true
	for cust in customers:
		var place: Dictionary = cust.get("place", {})
		if str(place.get("kind", "")) != "queue" or bool(cust.get("checkout_pending", false)):
			continue
		var free_seat := _first_free("seat", active_seats(), used)
		if free_seat < 0:
			break
		cust["place"] = {"kind": "seat", "index": free_seat}
		used[_place_key("seat", free_seat)] = true

func demand_progress() -> float:
	## Progression de la demande (0..1) : le meilleur de la réputation et du niveau de boutique.
	var rep_progress := clampf(reputation / MAX_REPUTATION, 0.0, 1.0)
	var shop_progress := clampf(float(shop_level_index) / maxf(1.0, float(c.shop_levels.size() - 1)), 0.0, 1.0)
	return maxf(rep_progress, shop_progress)

func effective_spawn_interval() -> float:
	return lerpf(BASE_SPAWN_INTERVAL, MIN_SPAWN_INTERVAL, demand_progress())

func effective_min_arrival_gap() -> float:
	return lerpf(BASE_ARRIVAL_GAP, MIN_ARRIVAL_GAP, demand_progress())

func current_spawn_interval() -> float:
	## Intervalle d'arrivée réel : demande, caissiers et téléphone, borné par le délai minimal dynamique.
	var cashier_mult := 1.0 + hired_cashier_count() * 0.15 + phone_bonus()
	var raw_interval := effective_spawn_interval() / maxf(1.0, demand_multiplier() * cashier_mult)
	return maxf(effective_min_arrival_gap(), raw_interval)

func phone_call_interval() -> float:
	return maxf(MIN_PHONE_INTERVAL, BASE_PHONE_INTERVAL / maxf(0.2, 1.0 + hired_cashier_count() * 0.2 + phone_bonus() * 2.0))

func effective_max_queue() -> int:
	return clampi(5 + int(floor(reputation / (MAX_REPUTATION / 20.0))), 1, 50)

func _unlocked_segments() -> Array:
	var out: Array = []
	for seg in c.segments:
		if reputation >= float(seg.rep):
			out.append(seg)
	return out

func _choose_device(segment: Dictionary) -> Dictionary:
	var eligible: Array = []
	var preferred: Array = []
	var event_cat := str(ops.active_event_category)
	for d in c.devices:
		if not is_device_unlocked(d):
			continue
		eligible.append(d)
		if segment.get("preferred", []).has(d.category) or (event_cat != "" and d.category == event_cat):
			preferred.append(d)
	if eligible.is_empty():
		return {}
	if not preferred.is_empty() and rng.randf() < 0.75:
		return preferred[rng.randi_range(0, preferred.size() - 1)]
	return eligible[rng.randi_range(0, eligible.size() - 1)]

## ignore_cooldown : force l'arrivée sans lire arrival_cooldown (timer régulier).
## from_phone : appel téléphonique, ignore et ne pose jamais arrival_cooldown.
func try_spawn_customer(ignore_cooldown: bool = false, from_phone: bool = false) -> bool:
	if not ignore_cooldown and not from_phone and arrival_cooldown > 0.0:
		return false
	if customers.size() >= effective_max_queue():
		return false
	if not has_any_staffed_bench():
		return false
	if not has_customer_capacity():
		return false
	var segs := _unlocked_segments()
	var segment: Dictionary = segs[rng.randi_range(0, segs.size() - 1)] if not segs.is_empty() else {}
	var device := _choose_device(segment)
	if device.is_empty():
		return false
	var place := _reserve_place()
	if place.is_empty():
		return false
	customer_counter += 1
	var need_ids: Array = []
	for need in reception_needs():
		need_ids.append(str(need.get("id", "")))
	var need_id := str(need_ids[posmod(customer_counter - 1, need_ids.size())]) if not need_ids.is_empty() else ""
	var has_female := false
	for cust in customers:
		if bool(cust.get("female", false)):
			has_female = true
			break
	var is_female := not has_female or rng.randf() < 0.5
	var names: Array = ["Alice", "Sofia", "Chloé", "Emma", "Léa", "Julie", "Sarah", "Manon"] if is_female else ["Marc", "Jean", "Pierre", "Luc", "Thomas", "David", "Nicolas", "Antoine"]
	var max_patience := (rng.randf_range(45.0, 90.0) + total_patience_bonus()) * maxf(0.5, float(segment.get("patience", 1.0)))
	var cust := {
		"id": "cust_%d" % customer_counter,
		"name": names[rng.randi_range(0, names.size() - 1)],
		"female": is_female,
		"level": rng.randi_range(1, 4),
		"max_patience": max_patience,
		"patience": max_patience,
		"satisfaction": 1.0,
		"need_id": need_id,
		"segment_id": str(segment.get("id", "segment_individuals")),
		"budget": float(segment.get("budget", 1.0)),
		"patience_mult": float(segment.get("patience", 1.0)),
		"rep_mult": float(segment.get("rep_mult", 1.0)),
		"device_ids": [device.id],
		"is_in_intake": false,
		"intake_complete": false,
		"checkout_pending": false,
		"arrived": false,
		"arrival_timer": 2.0,
		"checkout_ready": false,
		"checkout_timer": 0.0,
		"place": place,
	}
	clamp_segment_stats(cust)
	customers.append(cust)
	if not from_phone:
		arrival_cooldown = effective_min_arrival_gap()
	customer_added.emit(cust)
	_notify()
	return true

func customer_target_info(cust: Dictionary) -> Dictionary:
	if bool(cust.get("checkout_pending", false)):
		return {"point": GameContent.COUNTER_CHECKOUT, "seated": false}
	if bool(cust.get("is_in_intake", false)) or _has_intake_for(cust.id):
		return {"point": GameContent.COUNTER_FRONT, "seated": false}
	var p: Dictionary = cust.get("place", {})
	var kind := str(p.get("kind", "queue"))
	var idx := int(p.get("index", 0))
	if kind == "seat":
		var seats := GameContent.seat_points()
		return {"point": seats[clampi(idx, 0, seats.size() - 1)], "seated": true}
	var qp := GameContent.queue_points()
	return {"point": qp[clampi(idx, 0, qp.size() - 1)], "seated": false}

# ───────────────────────────── File de réparation ─────────────────────────────

func is_customer_in_repair(customer_id: String) -> bool:
	for bench_id in bench_jobs.keys():
		var job = bench_jobs[bench_id]
		if job != null and job.customer_id == customer_id:
			return true
	return false

func _has_intake_for(customer_id: String) -> bool:
	for task in intakes:
		if task.customer_id == customer_id:
			return true
	return false

func _has_checkout_for(customer_id: String) -> bool:
	for task in checkouts:
		if task.customer_id == customer_id:
			return true
	return false

func _bench_with_completed_job(customer_id: String) -> String:
	for bench_id in bench_completed.keys():
		var job = bench_completed[bench_id]
		if job != null and job.customer_id == customer_id:
			return bench_id
	return ""

func _try_auto_assign(bench_id: String) -> bool:
	if bench_jobs.get(bench_id) != null:
		return false
	if not is_bench_staffed(bench_id):
		return false
	var emp_id := bench_assigned_employee(bench_id)
	if is_employee_busy(emp_id):
		return false
	# Un établi dont la réparation attend l'encaissement ne peut pas être réutilisé :
	# sinon le job terminé serait écrasé et le client resterait bloqué en attente de caisse.
	if bench_completed.get(bench_id) != null:
		return false
	for cust in customers:
		if not bool(cust.arrived):
			continue
		if bool(cust.is_in_intake) or bool(cust.checkout_pending) or not bool(cust.intake_complete):
			continue
		if is_customer_in_repair(cust.id) or _has_intake_for(cust.id) or _has_checkout_for(cust.id):
			continue
		for dev_id in cust.device_ids:
			var data := device_by_id(dev_id)
			if data.is_empty():
				continue
			job_counter += 1
			var job := {
				"job_id": "job_%d" % job_counter,
				"customer_id": cust.id,
				"device_id": data.id,
				"base_time": float(data.repair_time),
				"remaining": float(data.repair_time),
				"price": float(data.price),
				"quoted": float(data.price) * maxf(0.1, float(cust.budget)),
				"material_cost": 0.0,
				"state": "in_progress",
			}
			bench_jobs[bench_id] = job
			_notify()
			return true
	return false

func _complete_repair(bench_id: String) -> void:
	var job = bench_jobs.get(bench_id)
	if job == null:
		return
	bench_jobs[bench_id] = null
	job.state = "completed"
	bench_completed[bench_id] = job
	var cust := customer_by_id(job.customer_id)
	if not cust.is_empty():
		cust.checkout_pending = true
		cust.checkout_ready = false
		cust.checkout_timer = 1.2
	_notify()

func _complete_checkout(bench_id: String, customer_id: String) -> void:
	var job = bench_completed.get(bench_id)
	if job == null or job.customer_id != customer_id:
		return
	var cust := customer_by_id(customer_id)
	if cust.is_empty():
		bench_completed[bench_id] = null
		return
	var device := device_by_id(str(job.device_id))
	if device.is_empty():
		# Appareil inconnu (sauvegarde altérée) : on libère le client au lieu de le bloquer.
		bench_completed[bench_id] = null
		cust.checkout_pending = false
		cust.checkout_ready = false
		return
	bench_completed[bench_id] = null
	var quality_mod := repair_quality_modifier(bench_id)
	var payout := float(job.quoted) if float(job.quoted) > 0.0 else float(job.price)
	var base_material_cost := float(job.material_cost)
	if base_material_cost <= 0.0:
		base_material_cost = min(float(device.difficulty) * 5.0, payout * 0.5)
	base_material_cost = min(base_material_cost, payout * 0.5)
	var material_cost := base_material_cost * parts_policy_cost_mult()
	var net_payout := (payout - material_cost) * (1.0 + renovation_bonus("payout"))
	var rep_reward := float(device.rep) * float(clamp_segment_stats(cust).rep_mult) * quality_rep_multiplier(quality_mod)
	var xp_gain := int(round(float(device.xp) * (1.0 + _room_bonus("xp"))))
	var cust_name := str(cust.name)
	var cust_sat := float(cust.satisfaction)
	# Besoins des zones : l'argent est inclus dans la recette, la réputation est ajoutée
	# à part pour ne pas modifier le gain de base (qualité / segment / plafond).
	var need_reward := staffing_need_rewards()
	var need_money := float(need_reward.get("money", 0.0))
	var need_rep := float(need_reward.get("rep", 0.0))
	var total_payout := net_payout + need_money
	_add_money_no_notify(total_payout)
	_add_rep_no_notify(rep_reward)
	_add_rep_no_notify(need_rep)
	_add_xp_no_notify(xp_gain)
	repairs_completed += 1
	clients_served += 1
	_remove_customer_internal(customer_id, "served")
	_report_contract_progress(str(device.category))
	_report_express_progress()
	_report_repair_operations(device, quality_mod, cust_sat, str(device.id))
	add_repair_pass_points(repair_pass_points_for_repair(clampf(cust_sat + parts_policy_satisfaction_delta(), 0.0, 1.0)))
	repair_paid.emit(bench_id, total_payout, rep_reward, xp_gain, cust_name, str(device.name))
	if need_money > 0.0 or need_rep > 0.0:
		staffing_bonus_paid.emit(bench_id, need_money, need_rep)
	_notify()

func _remove_customer_internal(customer_id: String, reason: String) -> void:
	var cust := customer_by_id(customer_id)
	if cust.is_empty():
		return
	for i in range(intakes.size() - 1, -1, -1):
		if intakes[i].customer_id == customer_id:
			intakes.remove_at(i)
	for i in range(checkouts.size() - 1, -1, -1):
		if checkouts[i].customer_id == customer_id:
			checkouts.remove_at(i)
	for i in range(customers.size() - 1, -1, -1):
		if customers[i].get("id", "") == customer_id:
			customers.remove_at(i)
			break
	customer_at_counter.erase(customer_id)
	_promote_queue_customers()
	customer_removed.emit(cust, reason)

func _lose_customer_at(index: int) -> void:
	var cust: Dictionary = customers[index]
	var cust_id := str(cust.id)
	_remove_customer_internal(cust_id, "lost")
	_report_quality_control_lost_customer()
	_add_rep_no_notify(-20.0)
	ops.satisfaction = clampf(float(ops.satisfaction) - 0.025, 0.0, 1.0)
	_add_rep_no_notify(-1.5)
	_toast("%s a perdu patience et quitté l'atelier (-21,5 rép.)." % cust.name, "warning")
	_notify()

func _tick_customers(delta: float) -> void:
	for i in range(customers.size() - 1, -1, -1):
		var cust: Dictionary = customers[i]
		if not bool(cust.arrived):
			cust.arrival_timer = float(cust.arrival_timer) - delta
			if float(cust.arrival_timer) <= 0.0:
				cust.arrived = true
		if _customer_in_service(cust):
			continue
		if bool(cust.arrived):
			cust.patience = float(cust.patience) - delta * customer_need_patience_mult(cust)
			cust.satisfaction = customer_waiting_satisfaction(cust)
		else:
			cust.patience = float(cust.patience) - delta
			cust.satisfaction = clampf(float(cust.patience) / maxf(1.0, float(cust.max_patience)), 0.0, 1.0)
		if float(cust.patience) <= 0.0:
			_lose_customer_at(i)

func _tick_spawn(delta: float) -> void:
	arrival_cooldown = maxf(0.0, arrival_cooldown - delta)
	if not has_customer_capacity():
		return
	spawn_timer -= delta
	if spawn_timer > 0.0:
		return
	if try_spawn_customer(true):
		spawn_timer = current_spawn_interval()

# ───────────────────────────── Réception (intake / checkout) ─────────────────────────────

func _has_hired_cashier() -> bool:
	return hired_cashier_count() > 0

func is_employee_in_intake(employee_id: String) -> bool:
	for task in intakes:
		if task.employee_id == employee_id:
			return true
	return false

func is_employee_in_checkout(employee_id: String) -> bool:
	for task in checkouts:
		if task.employee_id == employee_id:
			return true
	return false

func is_employee_busy(employee_id: String) -> bool:
	return is_employee_in_intake(employee_id) or is_employee_in_checkout(employee_id)

func _worker_ready_at_counter(employee_id: String) -> bool:
	if not world_attached:
		return true
	return bool(worker_at_counter.get(employee_id, false))

func _is_bench_present(bench_id: String) -> bool:
	if not world_attached:
		return true
	return bool(bench_present.get(bench_id, false))

func set_worker_at_counter(employee_id: String, at_counter: bool) -> void:
	if employee_id.is_empty():
		return
	if at_counter:
		worker_at_counter[employee_id] = true
	else:
		worker_at_counter.erase(employee_id)

func set_customer_at_counter(customer_id: String, at_counter: bool) -> void:
	if customer_id.is_empty():
		return
	if at_counter:
		customer_at_counter[customer_id] = true
	else:
		customer_at_counter.erase(customer_id)

func _customer_at_counter(customer_id: String) -> bool:
	if not world_attached:
		return true
	return bool(customer_at_counter.get(customer_id, false))

func set_bench_present(bench_id: String, present: bool) -> void:
	if bench_id.is_empty():
		return
	if present:
		bench_present[bench_id] = true
	else:
		bench_present.erase(bench_id)

func _reception_duration(base: float, emp: Dictionary) -> float:
	var speed := maxf(0.2, float(emp.get("speed", 1.0)))
	# La caisse et le bonus de réception s'appliquent aussi quand un technicien ou le gérant tient l'accueil.
	var mult := maxf(0.2, float(cash_desk().intake_speed) * (1.0 + _room_bonus("reception_speed")))
	return base / (speed * mult)

func _idle_reception_workers() -> Array:
	var result: Array = []
	if _has_hired_cashier():
		for emp in employees:
			if str(emp.role_type) == "cashier" and not is_employee_busy(emp.id):
				result.append(emp)
		return result
	if employees.is_empty():
		if str(bench_staff.get("bench_1", "")) == FREE_AGENT and bench_jobs.get("bench_1") == null and not is_employee_busy(FREE_AGENT):
			result.append(_free_agent_employee())
		return result
	for emp in tech_employees():
		if is_employee_busy(emp.id):
			continue
		var bid := str(emp.get("assigned_bench", ""))
		if bid == "" or not bench_levels.has(bid):
			continue
		if bench_jobs.get(bid) != null:
			continue
		result.append(emp)
	return result

func _has_idle_cashier() -> bool:
	for emp in cashier_employees():
		if not is_employee_busy(emp.id):
			return true
	return false

func _assign_checkouts() -> void:
	var workers := _idle_reception_workers()
	if workers.is_empty():
		return
	var candidates: Array = []
	for cust in customers:
		if not bool(cust.checkout_pending) or bool(cust.is_in_intake):
			continue
		if _has_checkout_for(cust.id):
			continue
		var bench_id := _bench_with_completed_job(cust.id)
		if bench_id != "":
			candidates.append({"customer": cust, "bench_id": bench_id})
	for i in mini(workers.size(), candidates.size()):
		var emp: Dictionary = workers[i]
		var cand: Dictionary = candidates[i]
		_start_checkout(emp, cand.customer, cand.bench_id)

func _start_checkout(emp: Dictionary, cust: Dictionary, bench_id: String) -> void:
	var duration := _reception_duration(BASE_CHECKOUT_DURATION, emp)
	if not bool(cust.get("checkout_ready", false)):
		cust.checkout_timer = min(float(cust.get("checkout_timer", 1.2)), 1.2)
	checkouts.append({"customer_id": cust.id, "employee_id": emp.id, "bench_id": bench_id, "remaining": duration, "total": duration})

func _assign_intakes() -> void:
	if customers.is_empty():
		return
	var workers := _idle_reception_workers()
	if workers.is_empty():
		return
	var candidates: Array = []
	for cust in customers:
		if not bool(cust.arrived) or bool(cust.is_in_intake) or bool(cust.intake_complete) or bool(cust.checkout_pending):
			continue
		if is_customer_in_repair(cust.id) or _has_intake_for(cust.id):
			continue
		candidates.append(cust)
	if candidates.is_empty():
		return
	# Pas de verrou « siège libre ou établi inoccupé » : un client déjà dans la file
	# peut toujours être accueilli, sinon un seul établi sérialise tout le service.
	for i in mini(workers.size(), candidates.size()):
		_start_intake(workers[i], candidates[i])

func _start_intake(emp: Dictionary, cust: Dictionary) -> void:
	var duration := _reception_duration(BASE_INTAKE_DURATION, emp)
	cust.is_in_intake = true
	intakes.append({"customer_id": cust.id, "employee_id": emp.id, "remaining": duration, "total": duration})

func _tick_reception(delta: float) -> void:
	_assign_checkouts()
	_assign_intakes()
	var rdelta := delta * boost_multiplier()
	for i in range(intakes.size() - 1, -1, -1):
		var task: Dictionary = intakes[i]
		if not _worker_ready_at_counter(task.employee_id) or not _customer_at_counter(str(task.customer_id)):
			continue
		task.remaining = float(task.remaining) - rdelta
		if float(task.remaining) <= 0.0:
			intakes.remove_at(i)
			var cust := customer_by_id(task.customer_id)
			if not cust.is_empty():
				cust.is_in_intake = false
				cust.intake_complete = true
			_notify()
	for i in range(checkouts.size() - 1, -1, -1):
		var task: Dictionary = checkouts[i]
		if not _worker_ready_at_counter(task.employee_id) or not _customer_at_counter(str(task.customer_id)):
			continue
		var cust := customer_by_id(task.customer_id)
		if cust.is_empty():
			checkouts.remove_at(i)
			continue
		if not bool(cust.get("checkout_ready", false)):
			cust.checkout_timer = float(cust.get("checkout_timer", 0.0)) - rdelta
			if float(cust.checkout_timer) <= 0.0:
				cust.checkout_ready = true
			continue
		task.remaining = float(task.remaining) - rdelta
		if float(task.remaining) <= 0.0:
			checkouts.remove_at(i)
			cust.checkout_pending = false
			_complete_checkout(task.bench_id, task.customer_id)

func _tick_phone(delta: float) -> void:
	if not _has_hired_cashier():
		return
	if phone_timer > 0.0:
		phone_timer = maxf(0.0, phone_timer - delta)
		if phone_timer > 0.0:
			return
	if not has_customer_capacity():
		return
	if not _has_idle_cashier():
		return
	if try_spawn_customer(false, true):
		phone_timer = phone_call_interval()

func get_worker_progress(employee_id: String) -> Dictionary:
	for task in intakes:
		if task.employee_id == employee_id:
			return {"type": "intake", "progress": clampf(1.0 - float(task.remaining) / maxf(0.001, float(task.total)), 0.0, 1.0), "bench_id": ""}
	for task in checkouts:
		if task.employee_id == employee_id:
			return {"type": "checkout", "progress": clampf(1.0 - float(task.remaining) / maxf(0.001, float(task.total)), 0.0, 1.0), "bench_id": str(task.bench_id)}
	var bid := _assigned_bench_of(employee_id)
	if bid != "" and bench_jobs.get(bid) != null:
		var job: Dictionary = bench_jobs[bid]
		return {"type": "repair", "progress": clampf(1.0 - float(job.remaining) / maxf(0.001, float(job.base_time)), 0.0, 1.0), "bench_id": bid}
	return {"type": "", "progress": 0.0, "bench_id": ""}

func _tick_benches(delta: float) -> void:
	for bench_id in bench_levels.keys():
		if not bench_levels.has(bench_id):
			continue
		if bench_jobs.get(bench_id) == null:
			_try_auto_assign(bench_id)
		var job = bench_jobs.get(bench_id)
		if job == null:
			continue
		if not is_bench_staffed(bench_id) or not _is_bench_present(bench_id):
			continue
		var modifier := repair_speed_multiplier(bench_id) * boost_multiplier()
		job.remaining = float(job.remaining) - delta * modifier
		if float(job.remaining) <= 0.0:
			_complete_repair(bench_id)

# ───────────────────────────── Salaires & tick global ─────────────────────────────

func _tick_salaries(delta: float) -> void:
	if employees.is_empty():
		salary_timer = 0.0
		return
	salary_timer += delta
	if salary_timer < SALARY_INTERVAL:
		return
	salary_timer -= SALARY_INTERVAL
	_pay_salaries()

func _pay_salaries() -> void:
	if employees.is_empty():
		return
	var total := 0.0
	var most_expensive: Dictionary = {}
	var max_wage := -1.0
	for emp in employees:
		var wage := float(emp.daily_wage)
		total += wage
		if wage > max_wage:
			max_wage = wage
			most_expensive = emp
	if money >= total:
		_add_money_no_notify(-total)
		_toast("Salaires versés : -%s." % fmt_money(total), "info")
		_notify()
		return
	if not most_expensive.is_empty():
		_fire_employee(most_expensive, "salaire impayé")
		_notify()

func tick(delta: float) -> void:
	if delta <= 0.0 or c.is_empty():
		return
	_tick_customers(delta)
	_tick_spawn(delta)
	_tick_reception(delta)
	_tick_benches(delta)
	_tick_phone(delta)
	_tick_contracts(delta)
	_tick_express(delta)
	_tick_operations(delta)
	_tick_salaries(delta)
	_tick_boost(delta)
	_tick_repair_pass()


# ───────────────────────────── Actions système ─────────────────────────────

func set_time_of_day(mode: String) -> bool:
	if not ["day", "dusk", "night"].has(mode):
		return false
	if time_of_day == mode:
		return true
	time_of_day = mode
	state_changed.emit()
	var labels := {"day": "Jour", "dusk": "Crépuscule", "night": "Nuit"}
	_toast("Ambiance : %s." % labels[mode], "info")
	return true

func toggle_weather(bit: int) -> bool:
	weather_mask = weather_mask ^ bit
	state_changed.emit()
	var names := {WEATHER_RAIN: "Pluie", WEATHER_FOG: "Brouillard", WEATHER_STORM: "Orage"}
	var on := (weather_mask & bit) != 0
	var feminine := bit == WEATHER_RAIN
	var state_word := ("activée" if feminine else "activé") if on else ("désactivée" if feminine else "désactivé")
	_toast("%s %s." % [names.get(bit, "Météo"), state_word], "info")
	return true

func add_full_money() -> bool:
	_add_money_no_notify(1000000.0)
	_notify()
	_toast("+1 000 000 € ajoutés (test).", "reward")
	return true

func add_full_reputation() -> bool:
	reputation = MAX_REPUTATION
	_notify()
	_toast("Réputation au plafond (%d) (test)." % int(MAX_REPUTATION), "reward")
	return true

func manual_save() -> bool:
	if save_game():
		_toast("Partie sauvegardée.", "success")
		return true
	_toast("Échec de la sauvegarde.", "warning")
	return false

func new_game() -> bool:
	start_fresh(true)
	return true

# ───────────────────────────── Menu : construction des lignes ─────────────────────────────

func _action_row(key: String, title: String, subtitle: String, price: String, action: Callable, can_act: bool, reason: String = "", opts: Dictionary = {}) -> Dictionary:
	return {
		"type": "row", "key": key, "title": title, "subtitle": subtitle, "price": price,
		"state": "action", "button": str(opts.get("button", "OK")), "can_act": can_act,
		"reason": reason, "action": action, "active": bool(opts.get("active", false)),
		"danger": bool(opts.get("danger", false)), "no_autosave": bool(opts.get("no_autosave", false)),
	}

func _locked_row(key: String, title: String, subtitle: String, price: String, status: String, opts: Dictionary = {}) -> Dictionary:
	return {
		"type": "row", "key": key, "title": title, "subtitle": subtitle, "price": price,
		"state": "locked", "button": "", "can_act": false, "reason": "", "action": Callable(),
		"status": status, "active": bool(opts.get("active", false)), "danger": false, "no_autosave": true,
	}

func _section(title: String) -> Dictionary:
	return {"type": "section", "title": title}

func _info_row(title: String, subtitle: String) -> Dictionary:
	return {"type": "info", "title": title, "subtitle": subtitle}

func get_menu_rows(tab: String) -> Array:
	match tab:
		"shop": return _rows_shop()
		"workbenches": return _rows_workbenches()
		"employees": return _rows_employees()
		"training": return _rows_training()
		"tools": return _rows_tools()
		"contracts": return _rows_contracts()
		"system": return _rows_system()
	return []

func _missing_reason(cost: float, rep_req: float) -> String:
	var parts: Array = []
	if money < cost:
		parts.append("Fonds insuffisants")
	if reputation < rep_req:
		parts.append("réputation insuffisante (%d requise)" % int(rep_req))
	if parts.is_empty():
		return ""
	return " et ".join(parts) + "."

func _rows_shop() -> Array:
	var rows: Array = []
	var cur := current_shop()
	var cur_tech_cap := mini(int(cur.max_techs), int(cur.max_benches))
	rows.append(_section("BOUTIQUE ACTUELLE"))
	rows.append(_info_row("%s — niveau %d" % [cur.name, shop_level_index + 1], "%s max · %s max · %s max · %s d'attente" % [_plur(int(cur.max_benches), "établi"), _plur(cur_tech_cap, "technicien"), _plur(max_cashiers(), "caissier"), _plur(active_seats(), "place")]))
	var nxt := next_shop()
	if nxt.is_empty():
		rows.append(_locked_row("shop_max", "Niveau maximum atteint", "Votre atelier est au sommet de son développement.", "", "Niveau max"))
	else:
		rows.append(_section("PROCHAIN LOCAL"))
		var unlocked_room := get_room_unlocked_at_shop(shop_level_index + 1)
		var nxt_seats := clampi(int(nxt.seats) + int(round(_room_bonus("seats"))), 1, MAX_SEATS)
		var nxt_cashiers := mini(int(nxt.max_cashiers), int(cash_desk().max_cashiers))
		var nxt_tech_cap := mini(int(nxt.max_techs), int(nxt.max_benches))
		var subtitle := "%s · %s · %s · %s" % [_plur(int(nxt.max_benches), "établi"), _plur(nxt_tech_cap, "technicien"), _plur(nxt_cashiers, "caissier"), _plur(nxt_seats, "place")]
		if not unlocked_room.is_empty():
			subtitle = "Débloque la pièce « %s » · %s" % [unlocked_room.name, subtitle]
		var can_act := money >= float(nxt.cost) and reputation >= float(nxt.rep)
		var reason := _missing_reason(float(nxt.cost), float(nxt.rep))
		rows.append(_action_row("shop_upgrade", "Passer à : %s" % nxt.name, subtitle, "Rép. %d · %s" % [int(nxt.rep), fmt_money(float(nxt.cost))], Callable(self, "upgrade_shop"), can_act, reason, {"button": "AMÉLIORER"}))
	rows.append_array(_rows_renovation())
	rows.append_array(_rows_parts_policy())
	return rows

func _policy_signed(v: float, digits: int = 2) -> String:
	var txt := fmt_num(absf(v), digits)
	if v > 0.0001:
		return "+" + txt
	if v < -0.0001:
		return "−" + txt
	return txt

func parts_policy_row_subtitle(summary: Dictionary) -> String:
	var mult := float(summary.get("cost_mult", 1.0))
	var cost_txt := "Pièces ×%s" % fmt_num(mult, 2)
	var pct := int(round((mult - 1.0) * 100.0))
	if pct > 0:
		cost_txt += " (+%d %%)" % pct
	elif pct < 0:
		cost_txt += " (−%d %%)" % absi(pct)
	return "%s · Qualité %s · Garantie < %s/5 · Satisfaction %s" % [cost_txt, _policy_signed(float(summary.get("quality_delta", 0.0))), fmt_num(float(summary.get("warranty_threshold", 3.4)), 2), _policy_signed(float(summary.get("satisfaction_delta", 0.0)))]

func _rows_parts_policy() -> Array:
	## Choix de la politique qualité des pièces (accès gratuit, sauvegardé immédiatement).
	var rows: Array = []
	var room_open := can_select_parts_policy()
	var active_pid := parts_policy_active_id()
	rows.append(_section("POLITIQUE QUALITÉ DES PIÈCES — RÉSERVE"))
	for raw_profile in parts_policy_profiles():
		if typeof(raw_profile) != TYPE_DICTIONARY:
			continue
		var pid := str((raw_profile as Dictionary).get("id", ""))
		if pid == "":
			continue
		var summary := parts_policy_summary(pid)
		var title := "Qualité pièces : %s" % str(summary.get("name", pid))
		var sub := parts_policy_row_subtitle(summary)
		if pid == active_pid:
			rows.append(_locked_row("parts_policy_" + pid, title, sub, "", "Actif"))
		else:
			var reason := "" if room_open else "Ouvrez la Réserve pour changer la qualité des pièces."
			rows.append(_action_row("parts_policy_" + pid, title, sub, "", Callable(self, "set_parts_policy").bind(pid), room_open, reason, {"button": "CHOISIR"}))
	return rows

func _rows_workbenches() -> Array:
	var rows: Array = []
	rows.append(_section("ÉTABLIS (%d / %d max)" % [bench_levels.size(), max_benches()]))
	var next_slot := next_free_bench_slot()
	var new_cost := float(c.new_bench_cost)
	for slot in c.bench_slots:
		var sid := str(slot.id)
		if bench_levels.has(sid):
			var lvl := bench_tier_index(sid)
			var tier: Dictionary = c.bench_tiers[lvl]
			var nxt := next_bench_tier(sid)
			if nxt.is_empty():
				rows.append(_locked_row("bench_max_" + sid, "%s — %s" % [slot.label, tier.name], "Niv. %d/%d · vitesse ×%s · qualité ×%s" % [lvl + 1, c.bench_tiers.size(), fmt_num(float(tier.speed), 2), fmt_num(float(tier.quality), 2)], "", "Niveau max"))
			else:
				var cost := float(nxt.cost)
				var sub := "Niv. %d → %d · vitesse ×%s · qualité ×%s" % [lvl + 1, lvl + 2, fmt_num(float(nxt.speed), 2), fmt_num(float(nxt.quality), 2)]
				rows.append(_action_row("bench_upgrade_" + sid, "Améliorer %s → %s" % [slot.label, nxt.name], sub, fmt_money(cost), Callable(self, "upgrade_workbench").bind(sid), money >= cost, "Fonds insuffisants.", {"button": "AMÉLIORER"}))
		elif not next_slot.is_empty() and sid == str(next_slot.id):
			if bench_levels.size() >= max_benches():
				rows.append(_locked_row("bench_buy", "Nouvel établi basique", "Capacité maximale de la boutique atteinte.", fmt_money(new_cost), "Bloqué"))
			else:
				var gating := room_def(str(slot.gating_room))
				var room_ok := is_room_unlocked_for_slot(sid)
				var sub := "Emplacement dans : %s" % gating.name
				var can_act := room_ok and money >= new_cost
				var reason := "Débloquez d'abord la pièce « %s »." % gating.name if not room_ok else "Fonds insuffisants."
				rows.append(_action_row("bench_buy", "Acheter un nouvel établi basique", sub, fmt_money(new_cost), Callable(self, "purchase_workbench"), can_act, reason, {"button": "ACHETER"}))
	if bench_levels.size() == c.bench_slots.size():
		rows.append(_info_row("Tous les emplacements sont occupés", "%s au maximum." % _plur(c.bench_slots.size(), "établi")))
	return rows

func _chain_rows(rows: Array, emp: Dictionary, role_type: String, ordinal: int = 1) -> void:
	var list: Array = c.cashier_roles if role_type == "cashier" else c.tech_roles
	var role := _role_for_employee(emp)
	var nxt := _next_role(list, str(role.id))
	var prefix := "cashier_" if role_type == "cashier" else "tech_"
	var eid := str(emp.id)
	var sub := "Niv. %d · Salaire %s/min · vitesse ×%s" % [int(emp.level), fmt_money(float(emp.daily_wage)), fmt_num(float(emp.speed), 2)]
	if role_type != "cashier":
		sub += " · qualité ×%s" % fmt_num(float(emp.quality), 2)
	# Numéro d'ordre du salarié : distingue les lignes d'un même rôle (le nom seul est le nom du rôle).
	var who := "%s n°%d" % [role.name, ordinal]
	var emp_meta := {"wage": float(emp.daily_wage), "emp_category": role_type}
	if not nxt.is_empty():
		var promo_cost := float(nxt.promo_cost)
		var promo_row := _action_row(prefix + "promo_" + eid, "%s → %s" % [who, nxt.name], sub, fmt_money(promo_cost), Callable(self, "promote_" + role_type).bind(str(nxt.id), eid), money >= promo_cost, "Fonds insuffisants pour cette promotion.", {"button": "PROMOUVOIR"})
		promo_row.merge(emp_meta)
		rows.append(promo_row)
	elif int(emp.level) < int(role.max_level):
		var lvl_cost := level_up_cost(emp)
		var lvl_row := _action_row(prefix + "level_" + eid, "%s — Niv. %d → %d" % [who, int(emp.level), int(emp.level) + 1], sub, fmt_money(lvl_cost), Callable(self, "upgrade_" + role_type).bind(eid), money >= lvl_cost, "Fonds insuffisants.", {"button": "AMÉLIORER"})
		lvl_row.merge(emp_meta)
		rows.append(lvl_row)
	else:
		var max_row := _locked_row(prefix + "max_" + eid, "%s — Niv. %d" % [who, int(emp.level)], sub, "", "Niveau max")
		max_row.merge(emp_meta)
		rows.append(max_row)
	var wage_txt := fmt_money(float(emp.daily_wage))
	var fire_sub := "Salaire %s/min · libère son poste" % wage_txt
	if role_type != "cashier":
		fire_sub = "Salaire %s/min · libère son établi" % wage_txt
		if hired_tech_count() <= 1:
			fire_sub += " et rappelle le gérant gratuit"
	var fire_row := _action_row(prefix + "fire_" + eid, "Licencier — %s" % who, fire_sub, "", Callable(self, "fire_employee").bind(eid), true, "", {"button": "LICENCIER", "danger": true})
	fire_row.merge(emp_meta)
	rows.append(fire_row)

func _rows_employees() -> Array:
	var rows: Array = []
	var overview := staffing_overview()
	var rewards: Dictionary = overview.get("rewards", {})
	rows.append(_section("BESOINS DES ZONES — COUVERTURE"))
	for type_key in ["technician", "cashier"]:
		var info: Dictionary = overview.get(type_key, {})
		var req := int(info.get("required", 0))
		var hired := int(info.get("hired", 0))
		var title := ""
		if req <= 0:
			title = "%s : aucun besoin" % str(info.get("label", ""))
		else:
			title = "%s : %d / %d (%d %%) · %s" % [str(info.get("label", "")), hired, req, int(info.get("percent", 0)), str(info.get("state_label", ""))]
		var subs: Array = []
		if req > 0:
			if int(info.get("missing", 0)) > 0:
				subs.append("Manque %s" % staff_need_text(int(info.get("missing", 0)), str(type_key)))
			else:
				subs.append("Couverture complète")
		if int(info.get("owner_included", 0)) > 0:
			subs.append("gérant inclus (+1 technicien)")
		var uncovered_names: Array = []
		for entry in info.get("uncovered", []):
			uncovered_names.append(str(entry.get("room_name", "")))
		if not uncovered_names.is_empty():
			subs.append("Zones à couvrir : %s" % ", ".join(uncovered_names))
		if req > 0:
			subs.append("Bonus par réparation : %s € · %s rép. (max %s € · %s rép.)" % [fmt_num(float(info.get("current_money", 0.0)), 2), fmt_num(float(info.get("current_rep", 0.0)), 2), fmt_num(float(info.get("full_money", 0.0)), 2), fmt_num(float(info.get("full_rep", 0.0)), 2)])
		rows.append(_info_row(title, " · ".join(subs)))
	if int(rewards.get("needs_total", 0)) > 0:
		rows.append(_info_row("Total des besoins : %s € · %s rép. par réparation" % [fmt_num(float(rewards.get("money", 0.0)), 2), fmt_num(float(rewards.get("rep", 0.0)), 2)], "Zones couvertes : %d / %d · partielles : %d · critiques : %d" % [int(rewards.get("complete", 0)), int(rewards.get("needs_total", 0)), int(rewards.get("short", 0)), int(rewards.get("critical", 0))]))
	else:
		rows.append(_info_row("Total des besoins : aucun", "Débloquez des pièces pour activer des besoins de personnel."))
	var tech_cap := mini(max_technicians(), c.bench_slots.size())
	rows.append(_section("TECHNICIENS (%d / %d)" % [hired_tech_count(), tech_cap]))
	var tech_ord := 0
	for emp in tech_employees():
		tech_ord += 1
		_chain_rows(rows, emp, "technician", tech_ord)
	var base_tech := _base_role(c.tech_roles)
	var max_techs := hired_tech_count() >= tech_cap
	var no_bench := hired_tech_count() >= bench_levels.size()
	if max_techs or no_bench:
		var why := "Limite de techniciens atteinte pour ce niveau de boutique." if max_techs else "Tous les établis sont occupés : achetez un établi."
		var tech_locked := _locked_row("tech_hire", "Embaucher un %s" % base_tech.name, why, _price(float(base_tech.hiring_cost)), "Bloqué")
		tech_locked.merge({"wage": float(base_tech.wage), "emp_category": "technician", "hired": hired_tech_count(), "cap": tech_cap})
		rows.append(tech_locked)
	else:
		var sub := "Salaire %s/min · %s" % [fmt_money(float(base_tech.wage)), _plur(bench_levels.size() - hired_tech_count(), "établi libre", "établis libres")]
		if hired_tech_count() == 0:
			sub += " · remplace le gérant gratuit"
		var tech_hire := _action_row("tech_hire", "Embaucher un %s" % base_tech.name, sub, _price(float(base_tech.hiring_cost)), Callable(self, "hire_technician").bind(str(base_tech.id)), money >= float(base_tech.hiring_cost), "Fonds insuffisants.", {"button": "EMBAUCHER"})
		tech_hire.merge({"wage": float(base_tech.wage), "emp_category": "technician", "hired": hired_tech_count(), "cap": tech_cap})
		rows.append(tech_hire)
	rows.append(_section("RÉCEPTION & CAISSIERS (%d / %d)" % [hired_cashier_count(), max_cashiers()]))
	var nxt_desk := next_cash_desk()
	if nxt_desk.is_empty():
		rows.append(_locked_row("desk_max", str(cash_desk().name), "La caisse est au niveau maximum.", "", "Niveau max"))
	else:
		var can_act := money >= float(nxt_desk.cost) and reputation >= float(nxt_desk.rep)
		var reason := _missing_reason(float(nxt_desk.cost), float(nxt_desk.rep))
		var sub := "%s · %s max · vitesse ×%s" % [str(nxt_desk.description).trim_suffix("."), _plur(mini(int(nxt_desk.max_cashiers), int(current_shop().max_cashiers)), "caissier"), fmt_num(float(nxt_desk.intake_speed), 2)]
		rows.append(_action_row("desk_upgrade", "Réception → %s" % nxt_desk.name, sub, "Rép. %d · %s" % [int(nxt_desk.rep), fmt_money(float(nxt_desk.cost))], Callable(self, "upgrade_cash_desk"), can_act, reason, {"button": "AMÉLIORER"}))
	var cash_ord := 0
	for emp in cashier_employees():
		cash_ord += 1
		_chain_rows(rows, emp, "cashier", cash_ord)
	var base_cashier := _base_role(c.cashier_roles)
	var cash_meta := {"wage": float(base_cashier.wage), "emp_category": "cashier", "hired": hired_cashier_count(), "cap": max_cashiers()}
	if hired_cashier_count() >= max_cashiers():
		var cash_locked := _locked_row("cashier_hire", "Embaucher un %s" % base_cashier.name, "Capacité d'accueil atteinte (caisse ou boutique).", _price(float(base_cashier.hiring_cost)), "Bloqué")
		cash_locked.merge(cash_meta)
		rows.append(cash_locked)
	else:
		var cash_hire := _action_row("cashier_hire", "Embaucher un %s" % base_cashier.name, "Salaire %s/min · répond au téléphone et encaisse" % fmt_money(float(base_cashier.wage)), _price(float(base_cashier.hiring_cost)), Callable(self, "hire_cashier").bind(str(base_cashier.id)), money >= float(base_cashier.hiring_cost), "Fonds insuffisants.", {"button": "EMBAUCHER"})
		cash_hire.merge(cash_meta)
		rows.append(cash_hire)
	return rows

func _rows_training() -> Array:
	var rows: Array = []
	rows.append(_section("FORMATIONS — bonus cumulatifs"))
	var available: Array = []
	var blocked: Array = []
	var done: Array = []
	for t in c.trainings:
		var sub := "%s · +%d %% vitesse · +%d %% qualité" % [t.description, int(round(float(t.speed) * 100.0)), int(round(float(t.quality) * 100.0))]
		if completed_trainings.has(t.id):
			done.append(_locked_row("training_" + str(t.id), t.name, sub, "", "Validée"))
		elif not training_prereqs_met(t):
			blocked.append(_locked_row("training_" + str(t.id), t.name, "%s · Requiert : %s" % [sub, _prereq_names(t.req)], "Prix : %s" % fmt_money(float(t.cost)), "Bloqué"))
		else:
			available.append(_action_row("training_" + str(t.id), t.name, sub, fmt_money(float(t.cost)), Callable(self, "complete_training").bind(str(t.id)), money >= float(t.cost), "Fonds insuffisants.", {"button": "SE FORMER"}))
	rows.append_array(available)
	rows.append_array(blocked)
	rows.append_array(done)
	return rows

func _rows_tools() -> Array:
	var rows: Array = []
	rows.append(_section("OUTILS"))
	for d in c.tools:
		var sub := "%s · +%d %% vitesse · +%d %% qualité" % [d.description, int(round(float(d.speed) * 100.0)), int(round(float(d.quality) * 100.0))]
		if purchased_ids.has(d.id):
			rows.append(_locked_row("tool_" + str(d.id), d.name, sub, "", "Possédé"))
		elif not _prereqs_met(d.req):
			rows.append(_locked_row("tool_" + str(d.id), d.name, "%s · Requiert : %s" % [sub, _prereq_names(d.req)], "Prix : %s" % fmt_money(float(d.cost)), "Bloqué"))
		else:
			rows.append(_action_row("tool_" + str(d.id), d.name, sub, fmt_money(float(d.cost)), Callable(self, "purchase_tool").bind(str(d.id)), money >= float(d.cost), "Fonds insuffisants.", {"button": "ACHETER"}))
	rows.append(_section("MACHINES"))
	for d in c.machines:
		var sub := "%s · +%d %% vitesse · +%d %% qualité" % [d.description, int(round(float(d.speed) * 100.0)), int(round(float(d.quality) * 100.0))]
		if not d.unlock_categories.is_empty():
			sub += " · débloque " + ", ".join(d.unlock_categories)
		if purchased_ids.has(d.id):
			rows.append(_locked_row("machine_" + str(d.id), d.name, sub, "", "Installée"))
		elif not _prereqs_met(d.req):
			rows.append(_locked_row("machine_" + str(d.id), d.name, "%s · Requiert : %s" % [sub, _prereq_names(d.req)], "Prix : %s" % fmt_money(float(d.cost)), "Bloqué"))
		else:
			rows.append(_action_row("machine_" + str(d.id), d.name, sub, fmt_money(float(d.cost)), Callable(self, "purchase_machine").bind(str(d.id)), money >= float(d.cost), "Fonds insuffisants.", {"button": "ACHETER"}))
	rows.append(_section("RECHERCHE"))
	for d in c.research:
		var sub := "%s · +%d %% vitesse · +%d %% qualité" % [d.description, int(round(float(d.speed) * 100.0)), int(round(float(d.quality) * 100.0))]
		if not d.unlock_categories.is_empty():
			sub += " · débloque " + ", ".join(d.unlock_categories)
		if purchased_ids.has(d.id):
			rows.append(_locked_row("research_" + str(d.id), d.name, sub, "", "Terminée"))
		elif not _prereqs_met(d.req):
			rows.append(_locked_row("research_" + str(d.id), d.name, "%s · Requiert : %s" % [sub, _prereq_names(d.req)], "Prix : %s" % fmt_money(float(d.cost)), "Bloqué"))
		else:
			rows.append(_action_row("research_" + str(d.id), d.name, sub, fmt_money(float(d.cost)), Callable(self, "purchase_research").bind(str(d.id)), money >= float(d.cost), "Fonds insuffisants.", {"button": "RECHERCHER"}))
	return rows

func _rows_repair_pass() -> Array:
	## Lecture pure : l'expiration est normalisée par tick(), le chargement et les actions.
	var def := repair_pass_def()
	var tiers := repair_pass_tiers()
	var info := repair_pass_info()
	var pts := int(info.points)
	var pass_header := _section("PASSE DE RÉPARATION — GRATUIT · %d JOURS" % int(def.get("duration_days", 7)))
	pass_header["pet_pass_header"] = "%d PALIERS" % tiers.size()
	var rows: Array = [pass_header]
	var next_def: Dictionary = info.next_tier
	var pts_txt := _group_number("%d" % pts)
	var max_txt := _group_number("%d" % int(info.max_points))
	var title := "Passe de réparation · %s / %s pts" % [pts_txt, max_txt]
	if int(info.tier) > 0:
		title = "Palier %d / %d · %s / %s pts" % [int(info.tier), int(info.tiers_total), pts_txt, max_txt]
	var subtitle := ""
	if next_def.is_empty():
		subtitle = "Tous les paliers sont atteints · %d / %d récupérés · %s restants" % [int(info.claimed_count), int(info.tiers_total), str(info.time_text)]
	else:
		var next_pts := int(next_def.get("points", 0))
		var need := maxi(0, next_pts - pts)
		subtitle = "Prochain palier : %s pts (encore %s) · %d / %d récupérés · %s restants" % [_group_number("%d" % next_pts), _group_number("%d" % need), int(info.claimed_count), int(info.tiers_total), str(info.time_text)]
	var rules := "+%d pts/réparation · +%d pts si client satisfait (≥ %d %%) · hors ligne : +%d pts/réparation (max %d par retour)" % [int(def.get("points_per_repair", 10)), int(def.get("satisfied_bonus", 5)), int(round(float(def.get("satisfied_threshold", 0.70)) * 100.0)), int(def.get("offline_points_per_repair", 5)), int(def.get("offline_points_cap", 300))]
	var status_row := _locked_row("pass_status", title, subtitle, rules, "GRATUIT")
	status_row["pass_progress"] = pts
	status_row["pass_required"] = maxi(1, int(info.max_points))
	status_row["pass_status"] = true
	rows.append(status_row)
	var claimable_count := 0
	for tier_def in tiers:
		var tier_number := int(tier_def.get("tier", 0))
		var threshold := int(tier_def.get("points", 0))
		var reward_text := repair_pass_reward_text(tier_def)
		var tier_state := repair_pass_tier_state(tier_number)
		if tier_state == "claimable":
			claimable_count += 1
			var claim_row := _action_row("pass_claim_%d" % tier_number, "Palier %d — %s" % [tier_number, reward_text], "Récompense atteinte · %s pts" % _group_number("%d" % threshold), "Gratuit", Callable(self, "claim_repair_pass_tier").bind(tier_number), true, "", {"button": "RÉCUPÉRER"})
			claim_row["pass_claim"] = true
			rows.append(claim_row)
		elif tier_state == "claimed":
			var claimed_row := _locked_row("pass_tier_%d" % tier_number, "Palier %d — %s" % [tier_number, reward_text], "%s pts · récupéré" % _group_number("%d" % threshold), "", "Récupéré")
			claimed_row["pass_state"] = "claimed"
			rows.append(claimed_row)
		else:
			var upcoming_row := _locked_row("pass_tier_%d" % tier_number, "Palier %d — %s" % [tier_number, reward_text], "%s pts · encore %s pts" % [_group_number("%d" % threshold), _group_number("%d" % maxi(0, threshold - pts))], "", "À venir")
			upcoming_row["pass_state"] = "upcoming"
			rows.append(upcoming_row)
	if pts >= int(info.max_points) and claimable_count == 0:
		rows.append(_info_row("Passe terminé — toutes les récompenses sont récupérées", "Prochain passe gratuit à l'expiration du délai."))
	return rows

func _quality_control_icon(def: Dictionary, index: int = 1) -> String:
	## Icône portée par la définition de contenu, avec repli sur le rang du contrôle.
	var icon := str(def.get("icon", ""))
	if icon != "":
		return icon
	match index:
		2:
			return "star"
		3:
			return "level"
	return "people"

func _quality_control_index(defs: Array, control_id: String) -> int:
	for i in defs.size():
		if typeof(defs[i]) == TYPE_DICTIONARY and str((defs[i] as Dictionary).get("id", "")) == control_id:
			return i + 1
	return 0

func _quality_preview_objectives(def: Dictionary) -> Array:
	## Objectifs d'un contrôle non lancé, présentés en pastilles PET « exigence ».
	var out: Array = []
	if typeof(def.get("objectives", [])) != TYPE_ARRAY:
		return out
	for raw in def.get("objectives", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var obj: Dictionary = raw
		out.append({
			"label": str(obj.get("label", "")),
			"metric": str(obj.get("metric", "")),
			"text": quality_objective_requirement_text(obj),
			"state": "pending",
		})
	return out

func _quality_state_objectives(info: Dictionary) -> Array:
	## Objectifs du contrôle actif, avec état validé / échoué / en attente.
	var out: Array = []
	if typeof(info.get("objectives", [])) != TYPE_ARRAY:
		return out
	for raw in info.get("objectives", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var obj: Dictionary = raw
		var st := "pending"
		if bool(obj.get("failed", false)):
			st = "failed"
		elif bool(obj.get("met", false)):
			st = "met"
		out.append({
			"label": str(obj.get("label", "")),
			"metric": str(obj.get("metric", "")),
			"text": str(obj.get("text", "")),
			"state": st,
		})
	return out

func _rows_quality_controls() -> Array:
	## Affichage compact dans l'onglet Contrats, sans nouveau widget permanent.
	## Les lignes portent les données nécessaires aux cartes bleues PET du HUD.
	var rows: Array = []
	var defs := quality_control_defs()
	var info := quality_control_state()
	var active_id := str(info.get("id", ""))
	var labeled_count := 0
	for raw_labeled in defs:
		if typeof(raw_labeled) == TYPE_DICTIONARY and quality_control_is_labeled(str((raw_labeled as Dictionary).get("id", ""))):
			labeled_count += 1
	var header := _section("CONTRÔLES QUALITÉ — 1 ACTIF MAXIMUM")
	header["pet_quality_header"] = true
	header["quality_header_badge"] = "%d / %d" % [labeled_count, defs.size()]
	rows.append(header)
	# Frise de parcours : 3 tuiles carrées façon PET (label acquis, actif, verrouillé).
	var track_items: Array = []
	for idx in defs.size():
		if typeof(defs[idx]) != TYPE_DICTIONARY:
			continue
		var track_def: Dictionary = defs[idx]
		var track_id := str(track_def.get("id", ""))
		var track_state := "available"
		if quality_control_is_labeled(track_id):
			track_state = "labeled"
		elif track_id == active_id:
			track_state = "active"
		elif not quality_control_prereq_met(track_def):
			track_state = "locked"
		elif active_id != "":
			track_state = "waiting"
		track_items.append({
			"id": track_id, "name": str(track_def.get("name", "")),
			"label_name": str(track_def.get("label_name", "")),
			"icon": _quality_control_icon(track_def, idx + 1), "state": track_state, "step": idx + 1,
		})
	rows.append({"type": "quality_overview", "items": track_items, "total": defs.size(), "labeled": labeled_count})
	if active_id != "":
		var active_def: Dictionary = info.def
		var active_index := _quality_control_index(defs, active_id)
		var status_text := "En cours"
		match str(info.get("status", "")):
			"ready": status_text = "Prêt"
			"failed": status_text = "Échoué"
		var status_row := _locked_row(
			"quality_active",
			"Contrôle en cours — %s" % str(active_def.get("name", "")),
			"Objectifs validés : %d/%d · %s" % [int(info.get("met_count", 0)), int(info.get("total", 0)), str(info.get("summary", ""))],
			"Récompense : %s · %s" % [quality_control_reward_text(active_def), quality_control_label_text(active_def)],
			status_text
		)
		status_row["quality_progress"] = int(info.get("met_count", 0))
		status_row["quality_required"] = maxi(1, int(info.get("total", 1)))
		status_row["pet_quality"] = "active"
		status_row["quality_kind"] = "active"
		status_row["quality_icon"] = _quality_control_icon(active_def, active_index)
		status_row["quality_step"] = "CONTRÔLE %d / %d" % [maxi(1, active_index), defs.size()]
		status_row["quality_objectives"] = _quality_state_objectives(info)
		status_row["quality_description"] = "Objectifs validés : %d/%d" % [int(info.get("met_count", 0)), int(info.get("total", 0))]
		rows.append(status_row)
		if str(info.get("status", "")) == "ready":
			var claim_row := _action_row("quality_claim", "Valider le contrôle — %s" % str(active_def.get("name", "")), "Tous les objectifs sont remplis. Le label permanent sera conservé dans la sauvegarde.", "Label : %s" % str(active_def.get("label_name", "")), Callable(self, "claim_quality_control"), true, "", {"button": "RÉCUPÉRER"})
			claim_row["pet_quality"] = "action"
			claim_row["quality_kind"] = "claim"
			claim_row["quality_icon"] = _quality_control_icon(active_def, active_index)
			claim_row["quality_step"] = "CONTRÔLE %d / %d" % [maxi(1, active_index), defs.size()]
			claim_row["quality_objectives"] = _quality_state_objectives(info)
			rows.append(claim_row)
		elif str(info.get("status", "")) == "failed":
			var fail_row := _info_row("Contrôle échoué — objectif dépassé", "Abandonnez ce contrôle pour recommencer, puis atteignez tous les objectifs.")
			fail_row["pet_quality_info"] = "danger"
			rows.append(fail_row)
		var abandon_row := _action_row("quality_abandon", "Abandonner le contrôle en cours", "Libère l'emplacement actif sans récompense. Les labels déjà obtenus restent permanents.", "", Callable(self, "abandon_quality_control"), true, "", {"button": "ABANDONNER", "danger": true})
		abandon_row["pet_quality"] = "danger"
		abandon_row["quality_kind"] = "abandon"
		abandon_row["quality_icon"] = "warning"
		abandon_row["quality_step"] = "CONTRÔLE %d / %d" % [maxi(1, active_index), defs.size()]
		rows.append(abandon_row)
	for idx in defs.size():
		var raw_start = defs[idx]
		if typeof(raw_start) != TYPE_DICTIONARY:
			continue
		var start_def: Dictionary = raw_start
		var cid := str(start_def.get("id", ""))
		if cid == active_id or quality_control_is_labeled(cid):
			continue
		var reward_line := "Récompense : %s · %s" % [quality_control_reward_text(start_def), quality_control_label_text(start_def)]
		var objectives_line := "Objectifs : %s" % quality_control_objectives_text(start_def)
		var step_txt := "CONTRÔLE %d / %d" % [idx + 1, defs.size()]
		if not quality_control_prereq_met(start_def):
			var req_def := quality_control_def(str(start_def.get("requires", "")))
			var locked_row := _locked_row("quality_locked_" + cid, "Contrôle qualité — %s" % str(start_def.get("name", "")), "%s · Requiert le label : %s" % [objectives_line, str(req_def.get("label_name", "contrôle précédent"))], reward_line, "Verrouillé")
			locked_row["pet_quality"] = "locked"
			locked_row["quality_kind"] = "locked"
			locked_row["quality_icon"] = _quality_control_icon(start_def, idx + 1)
			locked_row["quality_step"] = step_txt
			locked_row["quality_description"] = "Verrouillé : requiert le label %s." % str(req_def.get("label_name", "contrôle précédent"))
			locked_row["quality_requirement_summary"] = objectives_line
			rows.append(locked_row)
		elif active_id != "":
			var wait_row := _locked_row("quality_wait_" + cid, "Contrôle qualité — %s" % str(start_def.get("name", "")), "%s · Un seul contrôle actif à la fois." % objectives_line, reward_line, "En attente")
			wait_row["pet_quality"] = "waiting"
			wait_row["quality_kind"] = "waiting"
			wait_row["quality_icon"] = _quality_control_icon(start_def, idx + 1)
			wait_row["quality_step"] = step_txt
			wait_row["quality_description"] = "En attente : un seul contrôle actif à la fois."
			wait_row["quality_requirement_summary"] = objectives_line
			rows.append(wait_row)
		else:
			var start_row := _action_row("quality_start_" + cid, "Contrôle qualité — %s" % str(start_def.get("name", "")), "%s · %s" % [str(start_def.get("description", "")), objectives_line], reward_line, Callable(self, "start_quality_control").bind(cid), true, "", {"button": "DÉMARRER"})
			start_row["pet_quality"] = "action"
			start_row["quality_kind"] = "start"
			start_row["quality_icon"] = _quality_control_icon(start_def, idx + 1)
			start_row["quality_step"] = step_txt
			start_row["quality_objectives"] = _quality_preview_objectives(start_def)
			start_row["quality_description"] = str(start_def.get("description", ""))
			rows.append(start_row)
	var labels := quality_labels()
	if not labels.is_empty():
		rows.append(_section("LABELS QUALITÉ PERMANENTS — CONSERVÉS"))
		for idx in defs.size():
			var raw_label = defs[idx]
			if typeof(raw_label) != TYPE_DICTIONARY:
				continue
			var label_def: Dictionary = raw_label
			var lid := str(label_def.get("label_id", ""))
			if not labels.has(lid):
				continue
			var label_row := _locked_row("quality_label_" + lid, "Label permanent — %s" % str(label_def.get("label_name", "")), "Obtenu par « %s » · conservé définitivement." % str(label_def.get("name", "")), "", "Permanent")
			label_row["pet_quality"] = "label"
			label_row["quality_kind"] = "label"
			label_row["quality_icon"] = _quality_control_icon(label_def, idx + 1)
			label_row["quality_step"] = "CONTRÔLE %d / %d" % [idx + 1, defs.size()]
			rows.append(label_row)
	var all_labeled := true
	for raw_check in defs:
		if typeof(raw_check) == TYPE_DICTIONARY and not quality_control_is_labeled(str((raw_check as Dictionary).get("id", ""))):
			all_labeled = false
	if all_labeled and not defs.is_empty():
		var done_row := _info_row("Tous les contrôles qualité sont validés", "Tous les labels permanents sont acquis.")
		done_row["pet_quality_info"] = "success"
		rows.append(done_row)
	return rows

func _rows_contracts() -> Array:
	var rows: Array = _rows_express()
	rows.append_array(_rows_repair_pass())
	rows.append_array(_rows_quality_controls())
	rows.append(_section("CONTRATS"))
	var active_rows: Array = []
	var available: Array = []
	var locked: Array = []
	for def in c.contracts:
		var cid := str(def.id)
		if contracts_completed.has(cid):
			continue
		if contracts_active.has(cid):
			var data: Dictionary = contracts_active[cid]
			var row := _locked_row("contract_active_" + cid, str(def.title), "%s · Progression %d/%d · %s restantes" % [def.description, int(data.progress), int(def.required), _fmt_short_time(float(data.remaining))], "Récompense : %s · +%d rép." % [fmt_money(float(def.money)), int(def.rep)], "En cours")
			row["contract_id"] = cid
			row["contract_progress"] = int(data.progress)
			active_rows.append(row)
		elif not contract_prereqs_met(def):
			locked.append(_locked_row("contract_" + cid, def.title, "%s · Requiert : %s" % [def.description, _prereq_names(def.req)], "Rép. %d · Gratuit" % int(def.rep_req), "Bloqué"))
		else:
			var sub := "%s · %d réparations · %d s" % [def.description, int(def.required), int(def.time)]
			available.append(_action_row("contract_" + cid, def.title, sub, "Rép. %d · Gratuit" % int(def.rep_req), Callable(self, "start_contract").bind(cid), reputation >= float(def.rep_req), "Réputation insuffisante (%s/%d)." % [fmt_num(reputation, 1), int(def.rep_req)], {"button": "ACTIVER"}))
	rows.append_array(active_rows)
	rows.append_array(available)
	rows.append_array(locked)
	if active_rows.is_empty() and available.is_empty() and locked.is_empty():
		rows.append(_info_row("Tous les contrats sont terminés", "Votre atelier a honoré toutes ses commandes."))
	return rows

func set_grid_debug_visible(enabled: bool) -> void:
	## Active ou masque l'overlay de debug interne de la grille logique (touche F9).
	if grid_debug_visible == enabled:
		return
	grid_debug_visible = enabled
	grid_debug_toggled.emit(enabled)
	state_changed.emit()

func request_grid_debug_toggle() -> bool:
	set_grid_debug_visible(not grid_debug_visible)
	return grid_debug_visible

func _rows_system() -> Array:
	var rows: Array = []
	rows.append(_section("AMBIANCE — HEURE DE LA JOURNÉE"))
	rows.append(_action_row("sys_day", "Ambiance de jour", "Éclairage clair", "Jour", Callable(self, "set_time_of_day").bind("day"), true, "", {"button": "JOUR", "active": time_of_day == "day"}))
	rows.append(_action_row("sys_dusk", "Ambiance crépuscule", "Éclairage orange et violet", "Crépuscule", Callable(self, "set_time_of_day").bind("dusk"), true, "", {"button": "CRÉPUSCULE", "active": time_of_day == "dusk"}))
	rows.append(_action_row("sys_night", "Ambiance de nuit", "Éclairage bleu sombre", "Nuit", Callable(self, "set_time_of_day").bind("night"), true, "", {"button": "NUIT", "active": time_of_day == "night"}))
	rows.append(_section("MÉTÉO — CUMULABLE"))
	var rain := (weather_mask & WEATHER_RAIN) != 0
	var fog := (weather_mask & WEATHER_FOG) != 0
	var storm := (weather_mask & WEATHER_STORM) != 0
	rows.append(_action_row("sys_rain", "Pluie", "Activée · cumulable" if rain else "Désactivée", "", Callable(self, "toggle_weather").bind(WEATHER_RAIN), true, "", {"button": "DÉSACTIVER" if rain else "ACTIVER", "active": rain}))
	rows.append(_action_row("sys_fog", "Brouillard", "Activé · cumulable" if fog else "Désactivé", "", Callable(self, "toggle_weather").bind(WEATHER_FOG), true, "", {"button": "DÉSACTIVER" if fog else "ACTIVER", "active": fog}))
	rows.append(_action_row("sys_storm", "Orage", "Activé · cumulable" if storm else "Désactivé", "", Callable(self, "toggle_weather").bind(WEATHER_STORM), true, "", {"button": "DÉSACTIVER" if storm else "ACTIVER", "active": storm}))
	rows.append(_section("SAUVEGARDE & PARTIE"))
	rows.append(_action_row("system_save", "Sauvegarder la partie", "Écriture immédiate", "", Callable(self, "manual_save"), true, "", {"button": "SAUVEGARDER", "no_autosave": true}))
	rows.append(_action_row("system_new_game", "Nouvelle partie", "La sauvegarde actuelle sera supprimée", "", Callable(self, "new_game"), true, "", {"button": "RECOMMENCER", "danger": true, "no_autosave": true}))
	rows.append(_section("OUTILS DE TEST"))
	rows.append(_action_row("system_money", "Plein d'argent", "+1 000 000 €", "Test", Callable(self, "add_full_money"), true, "", {"button": "AJOUTER"}))
	rows.append(_action_row("system_rep", "Pleine réputation", "+%d réputation (plafond)" % int(MAX_REPUTATION), "Test", Callable(self, "add_full_reputation"), true, "", {"button": "AJOUTER"}))
	return rows

# ───────────────────────────── Sauvegarde / chargement ─────────────────────────────

func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)

func delete_save_files() -> void:
	for path in [save_path, save_path + ".bak", save_path + ".bak.tmp", save_path + ".tmp"]:
		var ap := _abs(path)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ap)

func save_game() -> bool:
	if c.is_empty():
		return false
	var data := {
		"godot_port": true,
		"save_version": SAVE_VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"money": money, "reputation": reputation, "level": level_from_xp(xp), "xp": mini(xp, XP_FOR_MAX_LEVEL),
		"workshops_count": workshops_count, "employees_count": employees.size(),
		"clients_served": clients_served, "repairs_completed": repairs_completed,
		"shop_level_index": shop_level_index, "cash_desk_level": cash_desk_level,
		"purchased_ids": purchased_ids.keys(),
		"completed_trainings": completed_trainings.keys(),
		"unlocked_rooms": unlocked_rooms.keys(),
		"room_items": _serialize_room_items(),
		"room_item_levels": _serialize_room_item_levels(),
		"placed_objects": placed_objects.duplicate(true),
		"bench_levels": bench_levels.duplicate(true),
		"bench_staff": bench_staff.duplicate(true),
		"bench_jobs": bench_jobs.duplicate(true),
		"bench_completed": bench_completed.duplicate(true),
		"employees": employees.duplicate(true),
		"customers": customers.duplicate(true),
		"contracts_active": contracts_active.duplicate(true),
		"contracts_completed": contracts_completed.keys(),
		"express_slots": express_slots.duplicate(true),
		"express_auto": express_auto,
		"daily_last_day": daily_last_day,
		"daily_streak": daily_streak,
		"parts_policy": parts_policy_active_id(),
		"repair_pass": repair_pass.duplicate(true),
		"weather_mask": weather_mask,
		"time_of_day": time_of_day,
		"ops": ops.duplicate(true),
		"customer_counter": customer_counter,
		"job_counter": job_counter,
	}
	var json := JSON.stringify(data, "\t")
	var tmp_path := save_path + ".tmp"
	var tmp_abs := _abs(tmp_path)
	var main_abs := _abs(save_path)
	var bak_abs := _abs(save_path + ".bak")
	DirAccess.make_dir_recursive_absolute(main_abs.get_base_dir())
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_warning("[Save] Impossible d'ouvrir le fichier temporaire : %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(json)
	var write_err := f.get_error()
	f.close()
	if write_err != OK:
		push_warning("[Save] Écriture du fichier temporaire incomplète : %s" % error_string(write_err))
		DirAccess.remove_absolute(tmp_abs)
		return false
	# Relit le fichier temporaire avant de toucher à la sauvegarde principale.
	if _read_save_file(tmp_path).is_empty():
		push_warning("[Save] Fichier temporaire invalide, sauvegarde annulée.")
		DirAccess.remove_absolute(tmp_abs)
		return false
	# Ne remplace le .bak que si la sauvegarde principale est saine : un fichier
	# principal corrompu ne doit jamais écraser la dernière bonne sauvegarde.
	if FileAccess.file_exists(save_path):
		if _read_save_file(save_path).is_empty():
			# Principal illisible : on retire aussi un .bak invalide pour ne pas garder un repli corrompu.
			if FileAccess.file_exists(save_path + ".bak") and _read_save_file(save_path + ".bak").is_empty():
				DirAccess.remove_absolute(bak_abs)
		else:
			var bak_tmp_abs := bak_abs + ".tmp"
			DirAccess.remove_absolute(bak_tmp_abs)
			if DirAccess.copy_absolute(main_abs, bak_tmp_abs) == OK:
				DirAccess.remove_absolute(bak_abs)
				if DirAccess.rename_absolute(bak_tmp_abs, bak_abs) != OK:
					DirAccess.remove_absolute(bak_tmp_abs)
					if DirAccess.copy_absolute(main_abs, bak_abs) != OK:
						push_warning("[Save] Copie de secours .bak impossible.")
			else:
				DirAccess.remove_absolute(bak_tmp_abs)
		if DirAccess.remove_absolute(main_abs) != OK and FileAccess.file_exists(save_path):
			# Ancien fichier principal verrouillé : on abandonne sans l'écraser.
			DirAccess.remove_absolute(tmp_abs)
			return false
	var err := DirAccess.rename_absolute(tmp_abs, main_abs)
	if err != OK:
		push_warning("[Save] Renommage impossible : %s" % error_string(err))
		if FileAccess.file_exists(save_path + ".bak") and DirAccess.copy_absolute(bak_abs, main_abs) != OK:
			push_warning("[Save] Restauration du principal depuis .bak impossible.")
		DirAccess.remove_absolute(tmp_abs)
		return false
	return true

func _serialize_room_items() -> Dictionary:
	var out: Dictionary = {}
	for room_id in room_items.keys():
		out[room_id] = room_items[room_id].keys()
	return out

func _serialize_room_item_levels() -> Dictionary:
	## Niveaux > 1 uniquement : un module installé sans entrée est au niveau 1.
	var out: Dictionary = {}
	for room_id in room_item_levels.keys():
		var by_room: Dictionary = room_item_levels[room_id]
		var kept: Dictionary = {}
		for item_id in by_room.keys():
			var lvl := clampi(int(by_room[item_id]), 1, room_item_level_cap(str(room_id), str(item_id)))
			if is_room_item_purchased(str(room_id), str(item_id)) and lvl > 1:
				kept[str(item_id)] = lvl
		if not kept.is_empty():
			out[str(room_id)] = kept
	return out

func _read_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var parsed: Dictionary = json.data
	if not bool(parsed.get("godot_port", false)):
		return {}
	# Validation structurelle : un fichier tronqué ou mal typé déclenche le repli .bak.
	var raw_version = parsed.get("save_version")
	if typeof(raw_version) != TYPE_INT and typeof(raw_version) != TYPE_FLOAT:
		return {}
	var version := int(raw_version)
	if version <= 0 or version > SAVE_VERSION:
		return {}
	for key in ["money", "reputation", "shop_level_index", "cash_desk_level"]:
		var t: int = typeof(parsed.get(key))
		if t != TYPE_FLOAT and t != TYPE_INT:
			return {}
	for key in ["purchased_ids", "completed_trainings", "unlocked_rooms", "employees", "customers", "contracts_completed"]:
		if typeof(parsed.get(key)) != TYPE_ARRAY:
			return {}
	for key in ["room_items", "bench_levels", "bench_staff", "bench_jobs", "bench_completed", "contracts_active", "ops"]:
		if typeof(parsed.get(key)) != TYPE_DICTIONARY:
			return {}
	var ri_check = parsed.get("room_items", {})
	for k in ri_check.keys():
		if typeof(ri_check[k]) != TYPE_ARRAY:
			return {}
	var bl_check = parsed.get("bench_levels", {})
	for k in bl_check.keys():
		var lt: int = typeof(bl_check[k])
		if lt != TYPE_INT and lt != TYPE_FLOAT:
			return {}
	var bs_check = parsed.get("bench_staff", {})
	for k in bs_check.keys():
		if typeof(bs_check[k]) != TYPE_STRING:
			return {}
	for key in ["employees", "customers"]:
		for entry in parsed.get(key, []):
			if typeof(entry) != TYPE_DICTIONARY:
				return {}
	for key in ["bench_jobs", "bench_completed"]:
		var jobs_check = parsed.get(key, {})
		for k in jobs_check.keys():
			if jobs_check[k] != null and typeof(jobs_check[k]) != TYPE_DICTIONARY:
				return {}
	# Champ additif v2 optionnel : niveaux de modules {room_id: {item_id: niveau}}.
	if parsed.has("room_item_levels"):
		if typeof(parsed.get("room_item_levels")) != TYPE_DICTIONARY:
			return {}
		var rl_check = parsed.get("room_item_levels", {})
		for k in rl_check.keys():
			if typeof(rl_check[k]) != TYPE_DICTIONARY:
				return {}
			for item_key in rl_check[k].keys():
				var lvl_t: int = typeof(rl_check[k][item_key])
				if lvl_t != TYPE_INT and lvl_t != TYPE_FLOAT:
					return {}
	if typeof(parsed.get("express_slots", [])) != TYPE_ARRAY:
		return {}
	# Champ additif v2 : absent d'une sauvegarde v1 (migration automatique vers liste vide).
	if parsed.has("placed_objects"):
		if typeof(parsed.get("placed_objects")) != TYPE_ARRAY:
			return {}
		for placed_entry in parsed.get("placed_objects", []):
			if typeof(placed_entry) != TYPE_DICTIONARY:
				return {}
			if typeof(placed_entry.get("uid")) != TYPE_STRING or typeof(placed_entry.get("building_id")) != TYPE_STRING:
				return {}
			for placed_key in ["cell_x", "cell_z", "rotation"]:
				var pt: int = typeof(placed_entry.get(placed_key))
				if pt != TYPE_INT and pt != TYPE_FLOAT:
					return {}
	return parsed

func load_game() -> bool:
	var data := _read_save_file(save_path)
	var from_backup := false
	if data.is_empty():
		data = _read_save_file(save_path + ".bak")
		if not data.is_empty():
			push_warning("[Save] Sauvegarde principale illisible, restauration depuis .bak.")
			from_backup = true
	if data.is_empty():
		data = _read_save_file(save_path + ".tmp")
		if not data.is_empty():
			push_warning("[Save] Sauvegarde principale et .bak illisibles, restauration depuis .tmp.")
			from_backup = true
	if data.is_empty():
		return false
	if c.is_empty():
		c = GameContent.build_content()
	_init_fresh_state()
	_loaded_with_changes = false
	boost_remaining = 0.0
	boost_cooldown = 0.0
	last_offline_summary = {}
	_pending_offline_text = ""
	var raw_daily_day = data.get("daily_last_day", -1)
	var raw_daily_streak = data.get("daily_streak", 0)
	daily_last_day = int(raw_daily_day) if (typeof(raw_daily_day) == TYPE_INT or typeof(raw_daily_day) == TYPE_FLOAT) else -1
	daily_streak = clampi(int(raw_daily_streak), 0, DAILY_REWARDS.size()) if (typeof(raw_daily_streak) == TYPE_INT or typeof(raw_daily_streak) == TYPE_FLOAT) else 0
	if daily_streak <= 0:
		daily_last_day = -1
	var raw_parts_policy = data.get("parts_policy", "")
	var saved_parts_policy := str(raw_parts_policy) if typeof(raw_parts_policy) == TYPE_STRING else ""
	parts_policy = saved_parts_policy if not parts_policy_def_by_id(saved_parts_policy).is_empty() else parts_policy_default()
	repair_pass = _sanitize_repair_pass(data.get("repair_pass"))
	if refresh_repair_pass():
		_loaded_with_changes = true
	# Statistiques de base
	money = maxf(0.0, float(data.get("money", 750.0)))
	day_income = 0.0
	day_income_day = _today_number()
	reputation = clampf(float(data.get("reputation", 10.0)), 0.0, MAX_REPUTATION)
	xp = clampi(int(data.get("xp", 0)), 0, XP_FOR_MAX_LEVEL)
	level = level_from_xp(xp)
	workshops_count = maxi(1, int(data.get("workshops_count", 1)))
	clients_served = maxi(0, int(data.get("clients_served", 0)))
	repairs_completed = maxi(0, int(data.get("repairs_completed", 0)))
	shop_level_index = clampi(int(data.get("shop_level_index", 0)), 0, c.shop_levels.size() - 1)
	cash_desk_level = clampi(int(data.get("cash_desk_level", 0)), 0, c.cash_desk_levels.size() - 1)
	for id in data.get("purchased_ids", []):
		purchased_ids[str(id)] = true
	for id in data.get("completed_trainings", []):
		completed_trainings[str(id)] = true
		purchased_ids[str(id)] = true
	unlocked_rooms = {"main_workshop": true}
	for id in data.get("unlocked_rooms", []):
		if not room_def(str(id)).is_empty():
			unlocked_rooms[str(id)] = true
	room_items = {}
	var saved_room_items = data.get("room_items", {})
	if typeof(saved_room_items) == TYPE_DICTIONARY:
		for room_id in saved_room_items.keys():
			var rid := str(room_id)
			if room_def(rid).is_empty():
				continue
			var items_set: Dictionary = {}
			for item_id in saved_room_items[room_id]:
				items_set[str(item_id)] = true
			room_items[rid] = items_set
	if not room_items.has("main_workshop"):
		room_items["main_workshop"] = {}
	room_items["main_workshop"]["workbench"] = true
	room_item_levels = {}
	var saved_levels = data.get("room_item_levels", {})
	if typeof(saved_levels) == TYPE_DICTIONARY:
		for room_id in saved_levels.keys():
			var lrid := str(room_id)
			if not room_items.has(lrid) or typeof(saved_levels[room_id]) != TYPE_DICTIONARY:
				continue
			var lvls: Dictionary = {}
			for item_id in saved_levels[room_id].keys():
				var lid := str(item_id)
				if not (room_items[lrid] as Dictionary).has(lid):
					continue
				var raw_lvl = saved_levels[room_id][item_id]
				lvls[lid] = clampi(int(raw_lvl), 1, room_item_level_cap(lrid, lid)) if (typeof(raw_lvl) == TYPE_INT or typeof(raw_lvl) == TYPE_FLOAT) else 1
			if not lvls.is_empty():
				room_item_levels[lrid] = lvls
	# Établis
	bench_levels = {}
	var saved_benches = data.get("bench_levels", {})
	if typeof(saved_benches) == TYPE_DICTIONARY:
		for bench_id in saved_benches.keys():
			var bid := str(bench_id)
			if slot_def(bid).is_empty():
				continue
			bench_levels[bid] = clampi(int(saved_benches[bench_id]), 0, c.bench_tiers.size() - 1)
	if not bench_levels.has("bench_1"):
		bench_levels["bench_1"] = 0
	var ordered_benches: Dictionary = {}
	for slot in c.bench_slots:
		if bench_levels.has(slot.id):
			ordered_benches[str(slot.id)] = bench_levels[slot.id]
	bench_levels = ordered_benches
	bench_staff = {}
	bench_jobs = {}
	bench_completed = {}
	var saved_staff = data.get("bench_staff", {})
	var saved_jobs = data.get("bench_jobs", {})
	var saved_completed = data.get("bench_completed", {})
	for bid in bench_levels.keys():
		var staff := ""
		if typeof(saved_staff) == TYPE_DICTIONARY:
			staff = str(saved_staff.get(bid, ""))
		bench_staff[bid] = staff
		bench_jobs[bid] = saved_jobs.get(bid, null) if typeof(saved_jobs) == TYPE_DICTIONARY else null
		bench_completed[bid] = saved_completed.get(bid, null) if typeof(saved_completed) == TYPE_DICTIONARY else null
	# Employés
	employees = []
	for raw in data.get("employees", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var emp: Dictionary = {
			"id": str(raw.get("id", "")),
			"role_id": str(raw.get("role_id", "")),
			"role_type": "cashier" if str(raw.get("role_type", "technician")) == "cashier" else "technician",
			"name": str(raw.get("name", raw.get("id", "Employé"))),
			"level": max(1, int(raw.get("level", 1))),
			"daily_wage": maxf(0.0, float(raw.get("daily_wage", 25.0))),
			"speed": max(0.1, float(raw.get("speed", 1.0))),
			"quality": max(0.1, float(raw.get("quality", 1.0))),
			"spec": str(raw.get("spec", "Smartphone")),
			"assigned_bench": str(raw.get("assigned_bench", "")),
		}
		if emp.id == "" or emp.id == FREE_AGENT:
			continue
		# Auto-réparation des rôles manquants / legacy.
		var is_cashier := str(emp.role_type) == "cashier"
		var list: Array = c.cashier_roles if is_cashier else c.tech_roles
		if _find_def(list, str(emp.role_id)).is_empty():
			emp.role_id = str(_base_role(list).id)
		# Un rôle de caissier force le type caissier.
		if not _find_def(c.cashier_roles, str(emp.role_id)).is_empty():
			emp.role_type = "cashier"
		employees.append(emp)
	employees_count = employees.size()
	# Clients
	customers = []
	for raw in data.get("customers", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cust: Dictionary = raw.duplicate(true)
		if str(cust.get("id", "")) == "":
			continue
		cust["name"] = str(cust.get("name", "Client"))
		cust["female"] = bool(cust.get("female", false))
		cust["max_patience"] = max(1.0, float(cust.get("max_patience", 60.0)))
		cust["patience"] = clampf(float(cust.get("patience", cust.max_patience)), 0.0, float(cust.max_patience))
		cust["satisfaction"] = float(cust.get("satisfaction", 1.0))
		clamp_segment_stats(cust)


		if typeof(cust.get("device_ids")) != TYPE_ARRAY:
			cust["device_ids"] = []
		if typeof(cust.get("place")) != TYPE_DICTIONARY:
			cust["place"] = {}
		cust["is_in_intake"] = false
		cust["intake_complete"] = bool(cust.get("intake_complete", false))
		cust["checkout_pending"] = bool(cust.get("checkout_pending", false))
		cust["arrived"] = bool(cust.get("arrived", true))
		cust["arrival_timer"] = 1.0 if not bool(cust.arrived) else 0.0
		cust["checkout_ready"] = false
		cust["checkout_timer"] = 1.2 if bool(cust.checkout_pending) else 0.0
		var saved_need := str(cust.get("need_id", ""))
		cust["need_id"] = saved_need if not reception_need_def(saved_need).is_empty() else _default_reception_need_id(str(cust.id))
		customers.append(cust)
	customer_counter = max(int(data.get("customer_counter", 0)), customers.size())
	for cust in customers:
		var suffix := str(cust.id).replace("cust_", "")
		if suffix.is_valid_int():
			customer_counter = max(customer_counter, int(suffix))
	job_counter = maxi(0, int(data.get("job_counter", 0)))
	for bid in bench_jobs.keys():
		for j in [bench_jobs[bid], bench_completed.get(bid)]:
			if typeof(j) == TYPE_DICTIONARY:
				var jid := str(j.get("job_id", ""))
				if jid.begins_with("job_") and jid.substr(4).is_valid_int():
					job_counter = maxi(job_counter, int(jid.substr(4)))
	# Contrats (terminés d'abord pour filtrer les contrats actifs cohérents)
	contracts_completed = {}
	for id in data.get("contracts_completed", []):
		contracts_completed[str(id)] = true
		purchased_ids[str(id)] = true
	contracts_active = {}
	var saved_active = data.get("contracts_active", {})
	if typeof(saved_active) == TYPE_DICTIONARY:
		for cid in saved_active.keys():
			var cid_s := str(cid)
			var def := contract_by_id(cid_s)
			if def.is_empty() or contracts_completed.has(cid_s):
				continue
			var raw_state = saved_active[cid]
			if typeof(raw_state) != TYPE_DICTIONARY:
				continue
			var remaining := float(raw_state.get("remaining", def.time))
			contracts_active[cid_s] = {"remaining": max(1.0, remaining), "progress": max(0, int(raw_state.get("progress", 0)))}
	# Commandes express (nouveau système : valeurs par défaut pour les anciennes sauvegardes)
	express_auto = bool(data.get("express_auto", false))
	express_slots = []
	var saved_express = data.get("express_slots", [])
	if typeof(saved_express) == TYPE_ARRAY and saved_express.size() > 0:
		for i in EXPRESS_SLOT_COUNT:
			express_slots.append(_load_express_slot(saved_express[i] if i < saved_express.size() else null))
	else:
		express_slots = [_new_express_order(), _express_waiting_slot()]
	# Opérations
	var saved_ops = data.get("ops", {})
	if typeof(saved_ops) == TYPE_DICTIONARY:
		var defaults := _default_ops()
		for key in defaults.keys():
			if saved_ops.has(key):
				ops[key] = saved_ops[key]
		if typeof(ops.offline) != TYPE_DICTIONARY:
			ops.offline = defaults.offline
		if typeof(ops.review_history) != TYPE_ARRAY:
			ops.review_history = []
		if _sanitize_loaded_missions(saved_ops):
			_loaded_with_changes = true
		if _sanitize_loaded_quality_controls(saved_ops):
			_loaded_with_changes = true
	weather_mask = int(data.get("weather_mask", 0)) & 7
	var tod := str(data.get("time_of_day", "day"))
	time_of_day = tod if ["day", "dusk", "night"].has(tod) else "day"
	# Objets placés sur la grille : migration additive, les sauvegardes v1 n'ont pas ce champ.
	placed_objects = []
	var saved_placed = data.get("placed_objects", [])
	if typeof(saved_placed) == TYPE_ARRAY:
		var seen_placed: Dictionary = {}
		for raw_placed in saved_placed:
			if typeof(raw_placed) != TYPE_DICTIONARY:
				continue
			var p_uid := str(raw_placed.get("uid", ""))
			var p_bid := str(raw_placed.get("building_id", ""))
			if p_uid == "" or p_bid == "" or seen_placed.has(p_uid):
				continue
			seen_placed[p_uid] = true
			placed_objects.append({
				"uid": p_uid, "building_id": p_bid,
				"cell_x": int(raw_placed.get("cell_x", 0)), "cell_z": int(raw_placed.get("cell_z", 0)),
				"rotation": posmod(int(raw_placed.get("rotation", 0)), 360),
			})
	_normalize_customer_places()
	ensure_all_techs_assigned()
	# Nettoie les jobs orphelins ou incohérents.
	_cleanup_loaded_jobs()
	# Un client libéré par le nettoyage peut maintenant prendre un siège libre.
	_promote_queue_customers()
	intakes = []
	checkouts = []
	worker_at_counter = {}
	customer_at_counter = {}
	bench_present = {}
	# Progression hors ligne.
	if apply_offline_progress(float(data.get("saved_at", 0.0))):
		_loaded_with_changes = true
	# Une sauvegarde restaurée depuis .bak ou .tmp est réécrite saine au prochain boot.
	if from_backup:
		_loaded_with_changes = true
	return true

func _cleanup_loaded_jobs() -> void:
	var valid_customer_ids: Dictionary = {}
	for cust in customers:
		valid_customer_ids[cust.id] = true
	var seen_job_customers: Dictionary = {}
	for bid in bench_levels.keys():
		var job = bench_jobs.get(bid)
		if job != null:
			if typeof(job) != TYPE_DICTIONARY or not valid_customer_ids.has(job.get("customer_id", "")) or device_by_id(str(job.get("device_id", ""))).is_empty() or not is_bench_staffed(bid) or seen_job_customers.has(str(job.get("customer_id", ""))):
				bench_jobs[bid] = null
			else:
				seen_job_customers[str(job.get("customer_id", ""))] = true
				if not job.has("base_time") or float(job.get("base_time", 0.0)) <= 0.0:
					var dev := device_by_id(str(job.get("device_id", "")))
					job["base_time"] = float(dev.get("repair_time", 10.0))
				job["remaining"] = max(0.1, float(job.get("remaining", job.base_time)))
				var job_dev := device_by_id(str(job.get("device_id", "")))
				var job_price := float(job.get("price", 0.0))
				if job_price <= 0.0:
					job_price = float(job_dev.get("price", 10.0))
				job["price"] = maxf(0.0, job_price)
				var job_quoted := float(job.get("quoted", 0.0))
				job["quoted"] = maxf(0.0, job_quoted if job_quoted > 0.0 else job_price)
				job["material_cost"] = maxf(0.0, float(job.get("material_cost", 0.0)))
				job["state"] = "in_progress"
		var cjob = bench_completed.get(bid)
		if cjob != null:
			if typeof(cjob) != TYPE_DICTIONARY or not valid_customer_ids.has(cjob.get("customer_id", "")) or device_by_id(str(cjob.get("device_id", ""))).is_empty():
				bench_completed[bid] = null
			else:
				cjob["state"] = "completed"
				var cjob_dev := device_by_id(str(cjob.get("device_id", "")))
				var cjob_price := float(cjob.get("price", 0.0))
				if cjob_price <= 0.0:
					cjob_price = float(cjob_dev.get("price", 10.0))
				cjob["price"] = maxf(0.0, cjob_price)
				var cjob_quoted := float(cjob.get("quoted", 0.0))
				cjob["quoted"] = maxf(0.0, cjob_quoted if cjob_quoted > 0.0 else cjob_price)
				cjob["material_cost"] = maxf(0.0, float(cjob.get("material_cost", 0.0)))
				var ccust := customer_by_id(str(cjob.get("customer_id", "")))
				if not ccust.is_empty():
					ccust["checkout_pending"] = true
					ccust["intake_complete"] = true
	# Un client en attente de caisse sans travail terminé associé serait bloqué pour toujours.
	for cust in customers:
		if bool(cust.get("checkout_pending", false)) and _bench_with_completed_job(str(cust.id)) == "":
			cust["checkout_pending"] = false
			cust["checkout_ready"] = false
			cust["checkout_timer"] = 0.0

func apply_offline_progress(saved_at: float) -> bool:
	if saved_at <= 0.0:
		return false
	var elapsed := maxf(0.0, Time.get_unix_time_from_system() - saved_at)
	var capped := minf(elapsed, OFFLINE_CAP_SECONDS)
	if capped < OFFLINE_MIN_SECONDS:
		return false
	var staffed := staffed_bench_count()
	if staffed <= 0:
		return false
	var repairs := int(minf(120.0, maxf(1.0, floorf(capped / 60.0 * staffed * 0.75))))
	if repairs <= 0:
		return false
	refresh_repair_pass()
	# Soldes avant la boucle : les récompenses de contrats et de commandes express
	# livrées hors ligne sont incluses dans le résumé affiché au joueur.
	var money_before := money
	var rep_before := reputation
	var xp_before := xp
	var level_before := level
	var offline_contracts := 0
	for _i in repairs:
		repairs_completed += 1
		clients_served += 1
		for cid in contracts_active.keys():
			var def := contract_by_id(cid)
			if def.is_empty() or not bool(def.any):
				continue
			contracts_active[cid].progress = int(contracts_active[cid].progress) + 1
			if int(contracts_active[cid].progress) >= int(def.required):
				_complete_contract(cid)
				offline_contracts += 1
		_report_express_progress(true)
	# Passe de réparation : 5 pts par réparation hors ligne, plafonnés par retour.
	var pass_def := repair_pass_def()
	var offline_pass_potential := mini(repairs * int(pass_def.get("offline_points_per_repair", 5)), int(pass_def.get("offline_points_cap", 300)))
	var offline_pass_points := add_repair_pass_points(offline_pass_potential, true)
	var base_money := repairs * 35.0 * (1.0 + renovation_bonus("payout"))
	var base_rep := repairs * 0.8
	var base_xp := int(round(repairs * 4.0))
	_add_money_no_notify(base_money)
	_add_rep_no_notify(base_rep)
	_add_xp_no_notify(base_xp, false)
	# Besoins des zones : même couverture qu'en jeu, ajoutés APRÈS les montants de base
	# (le résumé hors ligne les compte dans extra_money / extra_rep).
	var need_rewards := staffing_need_rewards()
	_add_money_no_notify(float(need_rewards.get("money", 0.0)) * float(repairs))
	_add_rep_no_notify(float(need_rewards.get("rep", 0.0)) * float(repairs))
	var offline_money := maxf(0.0, money - money_before)
	var offline_rep := maxf(0.0, reputation - rep_before)
	var offline_xp := maxi(0, xp - xp_before)
	var extra_money := maxf(0.0, offline_money - base_money)
	var extra_rep := maxf(0.0, offline_rep - base_rep)
	var extra_xp := maxi(0, offline_xp - base_xp)
	ops.offline = {
		"repairs": repairs, "clients": repairs, "money": offline_money, "reputation": offline_rep,
		"contracts": offline_contracts, "xp": offline_xp, "elapsed": capped, "staffed_benches": staffed,
		"extra_money": extra_money, "extra_rep": extra_rep, "extra_xp": extra_xp, "pass_points": offline_pass_points,
	}
	last_offline_summary = ops.offline.duplicate(true)
	var duration := fmt_num(capped / 3600.0, 1) + " h" if capped >= 3600.0 else "%d min" % int(capped / 60.0)
	var level_suffix := ""
	if level > level_before:
		var offline_bonus_pct := int(round(player_level_speed_bonus() * 100.0))
		level_suffix = " · Niveau %d%s (+%d %% vitesse)" % [level, " max" if player_level_is_maxed() else "", offline_bonus_pct]
	if offline_pass_points > 0:
		level_suffix += " · +%d pts de passe" % offline_pass_points
	_pending_offline_text = "Hors ligne (%s) : %s · +%s · +%s rép. · +%d XP%s" % [duration, _plur(repairs, "réparation"), fmt_money(offline_money), fmt_num(offline_rep, 1), offline_xp, level_suffix]
	offline_report.emit(_pending_offline_text)
	return true

func boot() -> void:
	_loaded_with_changes = false
	_pending_offline_text = ""
	var ok := load_game()
	if ok:
		if _loaded_with_changes:
			save_game()
		game_reset.emit()
		if _pending_offline_text != "":
			_toast(_pending_offline_text, "reward")
		else:
			_toast("Partie chargée.", "info")
	else:
		start_fresh(false)
