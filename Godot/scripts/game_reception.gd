extends "res://scripts/game_clients.gd"
## Réception de TycoonGame : bonus téléphone, accueil (intake), encaissement (checkout),
## suivi des travailleurs au comptoir et annulation des tâches d'un employé.
## S'appuie sur les clients et les contrats des modules de base, et sur le contrat de
## simulation déclaré dans game_clients.gd (implémenté dans game.gd).

# ───────────────────────────── Téléphone ─────────────────────────────

func phone_bonus() -> float:
	## Meilleur bonus téléphone entre la caisse et les caissiers embauchés.
	var bonus := float(cash_desk().phone_bonus)
	for emp in cashier_employees():
		var role := _role_for_employee(emp)
		bonus = maxf(bonus, float(role.get("phone_bonus", 0.0)))
	return bonus

# ───────────────────────────── Réception (intake / checkout) ─────────────────────────────

func _has_hired_cashier() -> bool:
	return hired_cashier_count() > 0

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
	# Les techniciens libres aident aussi l'accueil et la caisse, caissier embauché ou non.
	for emp in tech_employees():
		if is_employee_busy(emp.id):
			continue
		var bid := str(emp.get("assigned_bench", ""))
		if bid == "" or not bench_levels.has(bid):
			continue
		if bench_jobs.get(bid) != null:
			continue
		result.append(emp)
	if str(bench_staff.get("bench_1", "")) == FREE_AGENT and bench_jobs.get("bench_1") == null and not is_employee_busy(FREE_AGENT):
		result.append(_free_agent_employee())
	return result

func _has_idle_cashier() -> bool:
	for emp in cashier_employees():
		if not is_employee_busy(emp.id):
			return true
	return false

func _free_counter_slot() -> int:
	## Premier poste de service libre devant le comptoir (0 à 3), -1 si tous sont occupés.
	var used: Dictionary = {}
	for task in intakes:
		if task.has("slot"):
			used[int(task.slot)] = true
	for task in checkouts:
		if task.has("slot"):
			used[int(task.slot)] = true
	for i in 4:
		if not used.has(i):
			return i
	return -1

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
		var slot := _free_counter_slot()
		if slot < 0:
			break
		var emp: Dictionary = workers[i]
		var cand: Dictionary = candidates[i]
		_start_checkout(emp, cand.customer, cand.bench_id, slot)

func _start_checkout(emp: Dictionary, cust: Dictionary, bench_id: String, slot: int) -> void:
	var duration := _reception_duration(BASE_CHECKOUT_DURATION, emp)
	if not bool(cust.get("checkout_ready", false)):
		cust.checkout_timer = min(float(cust.get("checkout_timer", 1.2)), 1.2)
	checkouts.append({"customer_id": cust.id, "employee_id": emp.id, "bench_id": bench_id, "slot": slot, "remaining": duration, "total": duration})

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
	# Pas de verrou « siège libre ou établi inoccupé » : un client déjà dans la file
	# peut toujours être accueilli, sinon un seul établi sérialise tout le service.
	for i in mini(workers.size(), candidates.size()):
		var slot := _free_counter_slot()
		if slot < 0:
			break
		_start_intake(workers[i], candidates[i], slot)

func _start_intake(emp: Dictionary, cust: Dictionary, slot: int) -> void:
	var duration := _reception_duration(BASE_INTAKE_DURATION, emp)
	cust.is_in_intake = true
	intakes.append({"customer_id": cust.id, "employee_id": emp.id, "slot": slot, "remaining": duration, "total": duration})

func _tick_reception(delta: float) -> void:
	_assign_checkouts()
	_assign_intakes()
	var rdelta := delta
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
	if not has_customer_capacity() or not _can_accept_arrival():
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

# ───────────────────────────── Annulation des tâches d'un employé ─────────────────────────────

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

# ───────────────────────────── Contrat avec la simulation (implémenté dans game.gd) ─────────────────────────────
# Déclaré ici pour que la réception appelle ces méthodes directement, sans call() dynamique.

func cash_desk() -> Dictionary:
	return {}

func _role_for_employee(_emp: Dictionary) -> Dictionary:
	return {}

func tech_employees() -> Array:
	return []

func cashier_employees() -> Array:
	return []

func _free_agent_employee() -> Dictionary:
	return {}

func _assigned_bench_of(_employee_id: String) -> String:
	return ""
