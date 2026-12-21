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
signal level_up(new_level: int)
signal room_updated(room_id: String)
signal bench_added(bench_id: String)
signal bench_updated(bench_id: String)
signal game_reset
signal toast_requested(text: String, kind: String)
signal review_added(text: String, rating: float)
signal offline_report(text: String)
signal placement_requested(building_id: String)
signal placement_move_requested(uid: String)
signal placement_remove_requested(uid: String)
signal placement_scan_requested
signal grid_debug_toggled(enabled: bool)

## Chemin de sauvegarde (surchargeable par les tests pour ne jamais toucher la vraie partie).
static var save_path: String = "user://savegame.json"
const SAVE_VERSION := 2
const FREE_AGENT := "free_agent"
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
## Objets placés sur la grille (format v2, additif) : {uid, building_id, cell_x, cell_z, rotation}.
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
var boost_remaining: float = 0.0
var boost_cooldown: float = 0.0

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
		"active_market_event": "",
		"active_event_category": "",
		"market_event_remaining": 0.0,
		"event_timer": 0.0,
		"word_of_mouth_count": 0,
		"word_of_mouth_remaining": 0.0,
		"offline": {"repairs": 0, "clients": 0, "money": 0.0, "reputation": 0.0, "contracts": 0, "xp": 0, "elapsed": 0.0, "staffed_benches": 0},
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
	boost_remaining = 0.0
	boost_cooldown = 0.0
	last_offline_summary = {}
	employees = []
	customers = []
	intakes = []
	checkouts = []
	ops = _default_ops()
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
				total += float(bonuses[stat])
	return total

func total_speed_bonus() -> float:
	var b := 0.0
	for t in c.trainings:
		if completed_trainings.has(t.id):
			b += float(t.speed)
	for key in ["tools", "machines", "research"]:
		for d in c[key]:
			if purchased_ids.has(d.id):
				b += float(d.speed)
	b += _room_bonus("speed")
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
	## Qualité de l'établi : parts additives global (bornée), employé (bornée) et palier (0..+0,30).
	var emp := bench_operator(bench_id)
	var tier := bench_tier(bench_id)
	var emp_quality := float(emp.get("quality", 1.0)) if not emp.is_empty() else 1.0
	var qmod := 1.0 + global_quality_bonus() + employee_quality_bonus(emp_quality) + (float(tier.quality) - 1.0)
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
	_toast("Pièce débloquée : %s." % room.name, "success")
	return true

func can_purchase_room_item(room_id: String) -> bool:
	if not unlocked_rooms.has(room_id):
		return false
	var item := next_room_item(room_id)
	return not item.is_empty() and money >= float(item.cost)

func purchase_room_item(room_id: String) -> bool:
	if not unlocked_rooms.has(room_id):
		return false
	var item := next_room_item(room_id)
	if item.is_empty():
		return false
	if money < float(item.cost):
		_toast("Fonds insuffisants.", "warning")
		return false
	_add_money_no_notify(-float(item.cost))
	if not room_items.has(room_id):
		room_items[room_id] = {}
	room_items[room_id][item.id] = true
	var bonus: Dictionary = c.room_bonuses.get(item.id, {})
	if bonus.has("instant_rep"):
		_add_rep_no_notify(float(bonus.instant_rep))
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

# ───────────────────────────── Opérations / avis / objectifs ─────────────────────────────

func _add_money_no_notify(amount: float) -> void:
	money = max(0.0, money + amount)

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

func _complete_objective() -> void:
	ops.objective_cycle = int(ops.objective_cycle) + 1
	ops.objective_progress = 0
	ops.objective_remaining = OBJECTIVE_DURATION
	_add_money_no_notify(OBJECTIVE_REWARD_MONEY)
	_add_rep_no_notify(OBJECTIVE_REWARD_REP)
	_toast("Objectif atteint : +%s · +%d rép." % [fmt_money(OBJECTIVE_REWARD_MONEY), int(OBJECTIVE_REWARD_REP)], "reward")

func _resolve_warranty() -> void:
	if int(ops.pending_warranty) <= 0:
		return
	ops.pending_warranty = int(ops.pending_warranty) - 1
	ops.warranty_claims = int(ops.warranty_claims) + 1
	ops.satisfaction = clampf(float(ops.satisfaction) - 0.06, 0.0, 1.0)
	_add_rep_no_notify(-6.0)
	ops.warranty_timer = 45.0 if int(ops.pending_warranty) > 0 else 0.0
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
	var sat := clampf(customer_sat + _room_bonus("satisfaction"), 0.0, 1.0)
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
	ops.objective_progress = int(ops.objective_progress) + 1
	if rating >= 4.2:
		ops.word_of_mouth_count = int(ops.word_of_mouth_count) + 1
		ops.word_of_mouth_remaining = 90.0
	# Qualité maximale sans patience : note 3,0 (sous 3,4, garantie déclenchée) ;
	# patience pleine : note 5,0. La qualité est plafonnée, la patience reste décisive.
	if rating < 3.4:
		ops.pending_warranty = int(ops.pending_warranty) + 1
		if float(ops.warranty_timer) <= 0.0:
			ops.warranty_timer = 45.0
	elif rating >= 4.5:
		_add_rep_no_notify(1.5)
	if rating < 3.3:
		_add_rep_no_notify(-2.5)
	review_added.emit("%s · %s" % [rating_label, tone], rating)
	_toast("Avis client : %s/5 · %s" % [fmt_num(rating, 1), tone], "success" if rating >= 4.3 else ("warning" if rating < 3.2 else "info"))
	if int(ops.objective_progress) >= int(ops.objective_target):
		_complete_objective()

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
	ops.objective_remaining = float(ops.objective_remaining) - delta
	if float(ops.objective_remaining) <= 0.0:
		ops.objective_remaining = OBJECTIVE_DURATION
		ops.objective_progress = 0
		ops.objective_cycle = int(ops.objective_cycle) + 1
		changed = true
	if changed:
		_notify()

func objective_time_left() -> float:
	return max(0.0, float(ops.objective_remaining))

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
	var has_female := false
	for cust in customers:
		if bool(cust.get("female", false)):
			has_female = true
			break
	var is_female := not has_female or rng.randf() < 0.5
	var names: Array = ["Alice", "Sofia", "Chloé", "Emma", "Léa", "Julie", "Sarah", "Manon"] if is_female else ["Marc", "Jean", "Pierre", "Luc", "Thomas", "David", "Nicolas", "Antoine"]
	var max_patience := (rng.randf_range(45.0, 90.0) + _room_bonus("patience")) * maxf(0.5, float(segment.get("patience", 1.0)))
	var cust := {
		"id": "cust_%d" % customer_counter,
		"name": names[rng.randi_range(0, names.size() - 1)],
		"female": is_female,
		"level": rng.randi_range(1, 4),
		"max_patience": max_patience,
		"patience": max_patience,
		"satisfaction": 1.0,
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
	var material_cost := float(job.material_cost)
	if material_cost <= 0.0:
		material_cost = min(float(device.difficulty) * 5.0, payout * 0.5)
	material_cost = min(material_cost, payout * 0.5)
	var net_payout := payout - material_cost
	var rep_reward := float(device.rep) * float(clamp_segment_stats(cust).rep_mult) * quality_rep_multiplier(quality_mod)
	var xp_gain := int(round(float(device.xp) * (1.0 + _room_bonus("xp"))))
	var cust_name := str(cust.name)
	var cust_sat := float(cust.satisfaction)
	_add_money_no_notify(net_payout)
	_add_rep_no_notify(rep_reward)
	_add_xp_no_notify(xp_gain)
	repairs_completed += 1
	clients_served += 1
	_remove_customer_internal(customer_id, "served")
	_report_contract_progress(str(device.category))
	_report_express_progress()
	_report_repair_operations(device, quality_mod, cust_sat, str(device.id))
	repair_paid.emit(bench_id, net_payout, rep_reward, xp_gain, cust_name, str(device.name))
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
		if is_customer_in_repair(cust.id) or bool(cust.is_in_intake) or bool(cust.checkout_pending) or _has_intake_for(cust.id) or _has_checkout_for(cust.id):
			continue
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
		"placement": return _rows_placement()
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
		return rows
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

func _rows_contracts() -> Array:
	var rows: Array = _rows_express()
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

func _rows_placement() -> Array:
	## Onglet PLACER : catalogue de BuildingData + gestion des objets placés + diagnostic.
	var rows: Array = []
	rows.append(_section("CONSTRUIRE SUR LA GRILLE"))
	for raw_data in BuildingCatalog.all():
		var data := raw_data as BuildingData
		var rot_txt := "4 rotations" if data.allowed_rotations.size() >= 4 else ("rotations " + data.rotations_text())
		var subtitle := "%s · %d×%d cases · %s · %s" % [data.description, data.width_cells, data.length_cells, data.allowed_zones_text(), rot_txt]
		var rule_text := data.placement_rules_text()
		if rule_text != "":
			subtitle += " · " + rule_text
		rows.append(_action_row(
			"place_new_" + data.id, "Placer : %s" % data.display_name, subtitle,
			fmt_money(data.cost), Callable(self, "request_placement").bind(data.id),
			money >= data.cost, "Fonds insuffisants.", {"button": "PLACER", "no_autosave": true}
		))
	rows.append(_section("ÉLÉMENTS PLACÉS (%d)" % placed_objects.size()))
	if placed_objects.is_empty():
		rows.append(_info_row("Aucun élément placé", "Choisissez un bâtiment ci-dessus, puis cliquez sur la grille. R pivote, clic droit ou Échap annule."))
	else:
		for raw in placed_objects:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var rec: Dictionary = raw
			var uid := str(rec.get("uid", ""))
			if uid == "":
				continue
			var bd := BuildingCatalog.by_id(str(rec.get("building_id", "")))
			var nm := bd.display_name if bd != null else "Type inconnu (%s)" % str(rec.get("building_id", "?"))
			var info := "Case (%d, %d) · rotation %d°" % [int(rec.get("cell_x", 0)), int(rec.get("cell_z", 0)), int(rec.get("rotation", 0))]
			rows.append(_action_row("place_move_" + uid, "Déplacer : %s" % nm, info, "", Callable(self, "request_move_placement").bind(uid), bd != null, "Type inconnu.", {"button": "DÉPLACER", "no_autosave": true}))
			rows.append(_action_row("place_remove_" + uid, "Retirer : %s" % nm, info + " · remboursement 50 %", "", Callable(self, "request_remove_placement").bind(uid), true, "", {"button": "RETIRER", "danger": true, "no_autosave": true}))
	rows.append(_section("DIAGNOSTIC"))
	rows.append(_action_row("place_scan", "Vérifier la grille", "Scanne la scène et signale chevauchements, murs, hors-zone, accès bloqués, chemins coupés et désalignements", "", Callable(self, "request_grid_scan"), true, "", {"button": "SCANNER", "no_autosave": true}))
	return rows

func request_placement(building_id: String) -> bool:
	var data := BuildingCatalog.by_id(building_id)
	if data == null:
		return false
	if money < data.cost:
		_toast("Fonds insuffisants.", "warning")
		return false
	placement_requested.emit(building_id)
	return true

func request_move_placement(uid: String) -> bool:
	if BuildingCatalog.by_id(_placed_building_id(uid)) == null:
		return false
	placement_move_requested.emit(uid)
	return true

func request_remove_placement(uid: String) -> bool:
	if _placed_record_index(uid) < 0:
		return false
	placement_remove_requested.emit(uid)
	return true

func request_grid_scan() -> bool:
	placement_scan_requested.emit()
	return true

func set_grid_debug_visible(enabled: bool) -> void:
	## Active ou masque l'overlay de debug de la grille logique (outil de session).
	if grid_debug_visible == enabled:
		return
	grid_debug_visible = enabled
	grid_debug_toggled.emit(enabled)
	state_changed.emit()

func request_grid_debug_toggle() -> bool:
	set_grid_debug_visible(not grid_debug_visible)
	return grid_debug_visible

func _placed_record_index(uid: String) -> int:
	for i in placed_objects.size():
		var raw = placed_objects[i]
		if typeof(raw) == TYPE_DICTIONARY and str(raw.get("uid", "")) == uid:
			return i
	return -1

func _placed_building_id(uid: String) -> String:
	var idx := _placed_record_index(uid)
	if idx < 0:
		return ""
	return str((placed_objects[idx] as Dictionary).get("building_id", ""))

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
	rows.append(_action_row("system_grid_debug", "Grille logique (debug)", "Affiche la grille de placement par-dessus la scène · touche F9", "Debug", Callable(self, "request_grid_debug_toggle"), true, "", {"button": "MASQUER" if grid_debug_visible else "AFFICHER", "active": grid_debug_visible, "no_autosave": true}))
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
	# Statistiques de base
	money = maxf(0.0, float(data.get("money", 750.0)))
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
	var base_money := repairs * 35.0
	var base_rep := repairs * 0.8
	var base_xp := int(round(repairs * 4.0))
	_add_money_no_notify(base_money)
	_add_rep_no_notify(base_rep)
	_add_xp_no_notify(base_xp, false)
	var offline_money := maxf(0.0, money - money_before)
	var offline_rep := maxf(0.0, reputation - rep_before)
	var offline_xp := maxi(0, xp - xp_before)
	var extra_money := maxf(0.0, offline_money - base_money)
	var extra_rep := maxf(0.0, offline_rep - base_rep)
	var extra_xp := maxi(0, offline_xp - base_xp)
	ops.offline = {
		"repairs": repairs, "clients": repairs, "money": offline_money, "reputation": offline_rep,
		"contracts": offline_contracts, "xp": offline_xp, "elapsed": capped, "staffed_benches": staffed,
		"extra_money": extra_money, "extra_rep": extra_rep, "extra_xp": extra_xp,
	}
	last_offline_summary = ops.offline.duplicate(true)
	var duration := fmt_num(capped / 3600.0, 1) + " h" if capped >= 3600.0 else "%d min" % int(capped / 60.0)
	var level_suffix := ""
	if level > level_before:
		var offline_bonus_pct := int(round(player_level_speed_bonus() * 100.0))
		level_suffix = " · Niveau %d%s (+%d %% vitesse)" % [level, " max" if player_level_is_maxed() else "", offline_bonus_pct]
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
