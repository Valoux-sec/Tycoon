extends "res://scripts/game_contracts.gd"
## Clients de TycoonGame : places d'accueil, apparition, patience, avis, file de réparation,
## encaissement, perte de client et requêtes sur les tâches en cours.

# Géométrie immuable lue par chaque client à chaque image.
var _seat_targets := GameContent.seat_points()
var _queue_targets := GameContent.queue_points()

# ───────────────────────────── Places d'accueil ─────────────────────────────

func active_seats_for_shop(shop: Dictionary) -> int:
	return clampi(int(shop.get("seats", 1)) + int(round(_room_bonus("seats"))), 1, MAX_SEATS)

func active_seats() -> int:
	return active_seats_for_shop(current_shop())

# ───────────────────────────── Satisfaction d'attente des clients ─────────────────────────────

func customer_waiting_satisfaction(cust: Dictionary) -> float:
	## Satisfaction d'attente : part de patience restante (0 à 1).
	return clampf(float(cust.get("patience", 0.0)) / maxf(1.0, float(cust.get("max_patience", 60.0))), 0.0, 1.0)

func _customer_in_service(cust: Dictionary) -> bool:
	var cid := str(cust.get("id", ""))
	return is_customer_in_repair(cid) or bool(cust.get("is_in_intake", false)) or bool(cust.get("checkout_pending", false)) or _has_intake_for(cid) or _has_checkout_for(cid)

func clamp_segment_stats(cust: Dictionary) -> Dictionary:
	cust["patience_mult"] = maxf(0.1, float(cust.get("patience_mult", 1.0)))
	cust["budget"] = TycoonEconomy.clamp_segment_budget(float(cust.get("budget", 1.0)))
	cust["rep_mult"] = TycoonEconomy.clamp_segment_rep_mult(float(cust.get("rep_mult", 1.0)))
	return cust

func _report_repair_operations(device: Dictionary, quality_mod: float, customer_sat: float, device_id: String) -> void:
	var rating := TycoonEconomy.review_rating(quality_mod, customer_sat + total_satisfaction_bonus())
	var tone := "La réparation a pris trop de temps, je reste déçu."
	if rating >= TycoonEconomy.RATING_EXCELLENT_THRESHOLD:
		tone = "Excellent travail, je recommande vivement cet atelier."
	elif rating >= TycoonEconomy.WARRANTY_THRESHOLD:
		tone = "Réparation correcte et accueil agréable."
	ops.review_history.push_front({"rating": rating, "text": tone, "category": device.category, "device_id": device_id})
	if ops.review_history.size() > 30:
		ops.review_history.resize(30)
	ops.reviews_received = int(ops.reviews_received) + 1
	ops.satisfaction = clampf(lerpf(float(ops.satisfaction), rating / 5.0, TycoonEconomy.SATISFACTION_REVIEW_SMOOTHING), 0.0, 1.0)
	if TycoonEconomy.warranty_triggered(rating):
		ops.pending_warranty = int(ops.pending_warranty) + 1
		if float(ops.warranty_timer) <= 0.0:
			ops.warranty_timer = TycoonEconomy.WARRANTY_DELAY
	elif rating >= TycoonEconomy.RATING_EXCELLENT_THRESHOLD:
		_add_rep_no_notify(TycoonEconomy.EXCELLENT_REVIEW_REP_BONUS)
	if rating < TycoonEconomy.RATING_BAD_THRESHOLD:
		_add_rep_no_notify(-TycoonEconomy.BAD_REVIEW_REP_PENALTY)
	var review_kind := TycoonEconomy.review_kind(rating)
	_toast_card("AVIS CLIENT", tone, "%s/5" % fmt_num(rating, 1), review_kind)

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
	return free_queue_spots() > 0 or free_seats() > 0

func _can_accept_arrival() -> bool:
	# Un appareil en traitement et un en attente par établi en service.
	# Un hôte peut déjà préparer le dossier suivant. Les appels patientent
	# comme les passants. Les demandes en cours restent dans la boutique.
	if customers.size() < 2:
		return true
	var pending_limit := 2 * staffed_bench_count() + hired_cashier_count()
	return customers.size() < pending_limit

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

func _free_place(used: Dictionary, append_queue: bool = false) -> Dictionary:
	var seat := _first_free("seat", active_seats(), used)
	if seat >= 0:
		return {"kind": "seat", "index": seat}
	var queue := -1
	if append_queue:
		# Nouveau client : se place derrière le dernier de la file (pas dans un trou).
		var max_idx := -1
		for key in used.keys():
			var k := str(key)
			if k.begins_with("queue:"):
				max_idx = maxi(max_idx, int(k.substr(6)))
		queue = max_idx + 1
		if queue >= QUEUE_SPOTS or used.has(_place_key("queue", queue)):
			queue = _first_free("queue", QUEUE_SPOTS, used)
	else:
		queue = _first_free("queue", QUEUE_SPOTS, used)
	if queue >= 0:
		return {"kind": "queue", "index": queue}
	return {}

func _reserve_place() -> Dictionary:
	return _free_place(_used_places(), true)

func _compact_queue_places() -> void:
	## La file est une ligne continue : chaque client debout garde son ordre (index
	## croissant, ordre d'arrivée à égalité) et avance d'un cran quand un trou se ferme.
	var queued: Array = []
	for i in customers.size():
		var cust: Dictionary = customers[i]
		var place: Dictionary = cust.get("place", {})
		if str(place.get("kind", "")) == "queue":
			queued.append({"cust": cust, "idx": int(place.get("index", 0)), "pos": i})
	if queued.is_empty():
		return
	queued.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.idx) == int(b.idx):
			return int(a.pos) < int(b.pos)
		return int(a.idx) < int(b.idx))
	for slot in queued.size():
		var cust: Dictionary = queued[slot].cust
		cust["place"] = {"kind": "queue", "index": mini(slot, QUEUE_SPOTS - 1)}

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
	_compact_queue_places()
	_promote_queue_customers()

func _promote_queue_customers() -> void:
	## Comme dans Unity (ClientVisual.TryTakeFreeSeat) : le premier client debout de la
	## file (FIFO) prend le premier siège libre dès qu'une place se libère, puis la file
	## restante se compacte pour que chacun avance sans trou.
	var used: Dictionary = {}
	for cust in customers:
		var place: Dictionary = cust.get("place", {})
		if str(place.get("kind", "")) == "seat":
			used[_place_key("seat", int(place.get("index", -1)))] = true
	var queued: Array = []
	for i in customers.size():
		var cust: Dictionary = customers[i]
		var place: Dictionary = cust.get("place", {})
		if str(place.get("kind", "")) != "queue" or bool(cust.get("checkout_pending", false)):
			continue
		queued.append({"cust": cust, "idx": int(place.get("index", 0)), "pos": i})
	queued.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.idx) == int(b.idx):
			return int(a.pos) < int(b.pos)
		return int(a.idx) < int(b.idx))
	for entry in queued:
		var free_seat := _first_free("seat", active_seats(), used)
		if free_seat < 0:
			break
		var cust: Dictionary = entry.cust
		cust["place"] = {"kind": "seat", "index": free_seat}
		used[_place_key("seat", free_seat)] = true
	_compact_queue_places()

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
	## Intervalle d'arrivée : demande (réputation/boutique) et accueil, borné par le délai minimal.
	var cashier_mult := 1.0 + hired_cashier_count() * TycoonEconomy.CASHIER_SPAWN_BONUS + phone_bonus()
	var raw_interval := effective_spawn_interval() / maxf(1.0, cashier_mult)
	return maxf(effective_min_arrival_gap(), raw_interval)

func phone_call_interval() -> float:
	return TycoonEconomy.phone_call_interval(BASE_PHONE_INTERVAL, MIN_PHONE_INTERVAL, hired_cashier_count(), phone_bonus())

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
	for d in c.devices:
		if not is_device_unlocked(d):
			continue
		eligible.append(d)
		if segment.get("preferred", []).has(d.category):
			preferred.append(d)
	if eligible.is_empty():
		return {}
	if not preferred.is_empty() and rng.randf() < 0.75:
		return preferred[rng.randi_range(0, preferred.size() - 1)]
	return eligible[rng.randi_range(0, eligible.size() - 1)]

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
	var max_patience := (rng.randf_range(45.0, 90.0) + total_patience_bonus()) * maxf(0.5, float(segment.get("patience", 1.0)))
	var cust := {
		"id": "cust_%d" % customer_counter,
		"name": names[rng.randi_range(0, names.size() - 1)],
		"female": is_female,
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

func _customer_counter_point(customer_id: String) -> Vector3:
	## Point de service du poste affecté au client (accueil ou encaissement).
	for task in checkouts:
		if str(task.customer_id) == customer_id:
			return GameContent.counter_service_point(int(task.get("slot", 0)))
	for task in intakes:
		if str(task.customer_id) == customer_id:
			return GameContent.counter_service_point(int(task.get("slot", 0)))
	return GameContent.counter_service_point(0)

func customer_target_info(cust: Dictionary) -> Dictionary:
	# Seul le client pris en charge se rend au guichet ; "counter" indique qu'il y compte.
	if _has_checkout_for(str(cust.id)):
		return {"point": _customer_counter_point(str(cust.id)), "seated": false, "counter": true}
	if bool(cust.get("is_in_intake", false)) or _has_intake_for(cust.id):
		return {"point": _customer_counter_point(str(cust.id)), "seated": false, "counter": true}
	var p: Dictionary = cust.get("place", {})
	var kind := str(p.get("kind", "queue"))
	var idx := int(p.get("index", 0))
	if kind == "seat":
		var seats := _seat_targets
		var seat: Dictionary = seats[clampi(idx, 0, seats.size() - 1)]
		return {"point": seat.pos, "seated": true, "counter": false}
	var qp := _queue_targets
	return {"point": qp[clampi(idx, 0, qp.size() - 1)], "seated": false, "counter": false}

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
				"quality_mod": repair_quality_modifier(bench_id),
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
		bench_completed[bench_id] = null
		cust.checkout_pending = false
		cust.checkout_ready = false
		return
	bench_completed[bench_id] = null
	# Qualité figée au démarrage de la réparation : les achats/formations faits ensuite ne la changent pas.
	var quality_mod := repair_quality_modifier(bench_id)
	if _has_valid_quality_snapshot(job):
		quality_mod = float(job.get("quality_mod", quality_mod))
	var payout := float(job.quoted) if float(job.quoted) > 0.0 else float(job.price)
	var income := TycoonEconomy.repair_income(payout, float(device.difficulty))
	var net_payout := float(income.net)
	var rep_reward := TycoonEconomy.repair_reputation(float(device.rep), float(clamp_segment_stats(cust).rep_mult), quality_mod)
	var xp_gain := TycoonEconomy.repair_xp(int(device.xp), _room_bonus("xp"))
	var cust_name := str(cust.name)
	var cust_sat := float(cust.satisfaction)
	_add_money_no_notify(net_payout)
	_recent_repairs.append(Vector2(shop_seconds, net_payout))
	_add_rep_no_notify(rep_reward)
	_add_xp_no_notify(xp_gain)
	repairs_completed += 1
	clients_served += 1
	_remove_customer_internal(customer_id, "served")
	_report_contract_progress(str(device.category))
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
	_add_rep_no_notify(-TycoonEconomy.LOST_CUSTOMER_REP_PENALTY)
	ops.satisfaction = clampf(float(ops.satisfaction) - TycoonEconomy.LOST_CUSTOMER_SATISFACTION_LOSS, 0.0, 1.0)
	_toast_card("CLIENT PERDU", "%s a perdu patience et quitte l'atelier" % cust.name, "−%s rép." % fmt_num(TycoonEconomy.LOST_CUSTOMER_REP_PENALTY, 0), "warning")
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
		cust.patience = float(cust.patience) - delta
		cust.satisfaction = customer_waiting_satisfaction(cust)
		if float(cust.patience) <= 0.0:
			_lose_customer_at(i)

func _tick_spawn(delta: float) -> void:
	arrival_cooldown = maxf(0.0, arrival_cooldown - delta)
	if not has_customer_capacity():
		return
	spawn_timer -= delta
	if spawn_timer > 0.0 or not _can_accept_arrival():
		return
	if try_spawn_customer(true):
		spawn_timer = current_spawn_interval()

# ───────────────────────────── Requêtes de tâches ─────────────────────────────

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

# ───────────────────────────── Contrat avec la simulation (modules supérieurs game_reception.gd et game.gd) ─────────────────────────────
# Déclaré ici pour que ce module appelle ces méthodes directement, sans call() dynamique.

func current_shop() -> Dictionary:
	return {}

func phone_bonus() -> float:
	return 0.0

func hired_cashier_count() -> int:
	return 0

func total_satisfaction_bonus() -> float:
	return 0.0

func total_patience_bonus() -> float:
	return 0.0

func is_device_unlocked(_device: Dictionary) -> bool:
	return false

func has_any_staffed_bench() -> bool:
	return false

func staffed_bench_count() -> int:
	return 0

func is_bench_staffed(_bench_id: String) -> bool:
	return false

func bench_assigned_employee(_bench_id: String) -> String:
	return ""

func repair_quality_modifier(_bench_id: String) -> float:
	return 1.0

func device_by_id(_id: String) -> Dictionary:
	return {}
