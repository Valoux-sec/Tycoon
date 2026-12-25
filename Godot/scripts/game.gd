class_name TycoonGame
extends "res://scripts/game_delivery.gd"
## Simulation du tycoon Godot 4.8 : boucle client → diagnostic → réparation → paiement →
## investissement → agrandissement. Trois ressources : argent, réputation et expérience.
## L'état et l'initialisation sont dans game_core.gd, la sauvegarde/migration dans
## game_save.gd, les contrats dans game_contracts.gd, les clients dans game_clients.gd,
## la réception dans game_reception.gd, et les lignes de menu dans game_menus.gd.

# ───────────────────────────── Simulation de l'atelier ─────────────────────────────

func start_fresh(delete_save: bool = false, announce: bool = true) -> void:
	if c.is_empty():
		c = GameContent.build_content()
	if delete_save:
		delete_save_files()
	_init_fresh_state()
	rng.randomize()
	game_reset.emit()
	state_changed.emit()
	if announce:
		_toast("Nouvelle partie : votre accueil est prêt.", "info")

func current_shop() -> Dictionary:
	return c.shop_levels[clampi(shop_level_index, 0, c.shop_levels.size() - 1)]

func next_shop() -> Dictionary:
	if shop_level_index + 1 < c.shop_levels.size():
		return c.shop_levels[shop_level_index + 1]
	return {}

func max_benches() -> int:
	return int(current_shop().max_benches)

func max_technicians() -> int:
	return max_technicians_for_shop(current_shop())

func max_technicians_for_shop(shop: Dictionary) -> int:
	return mini(int(shop.max_benches), c.bench_slots.size())

func cash_desk() -> Dictionary:
	return c.cash_desk_levels[clampi(cash_desk_level, 0, c.cash_desk_levels.size() - 1)]

func next_cash_desk() -> Dictionary:
	if cash_desk_level + 1 < c.cash_desk_levels.size():
		return c.cash_desk_levels[cash_desk_level + 1]
	return {}

func max_cashiers() -> int:
	return min(int(current_shop().max_cashiers), int(cash_desk().max_cashiers))

func room_def(room_id: String) -> Dictionary:
	return _find_def(c.rooms, room_id)

func device_by_id(id: String) -> Dictionary:
	return _find_def(c.devices, id)

func room_name(room_id: String) -> String:
	var d := room_def(room_id)
	return d.get("name", room_id)

func _name_for_id(id: String) -> String:
	for key in ["trainings", "tools"]:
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

func total_satisfaction_bonus() -> float:
	return _room_bonus("satisfaction")

func total_patience_bonus() -> float:
	var parking := int(unlocked_rooms.has("parking_part_1")) + int(unlocked_rooms.has("parking_part_2"))
	return _room_bonus("patience") + parking * GameContent.PARKING_PATIENCE

func total_speed_bonus() -> float:
	var b := 0.0
	for t in c.trainings:
		if completed_trainings.has(t.id):
			b += float(t.speed)
	for d in c.tools:
		if purchased_ids.has(d.id):
			b += float(d.speed)
	return b + _room_bonus("speed")

func total_quality_bonus() -> float:
	var b := 0.0
	for t in c.trainings:
		if completed_trainings.has(t.id):
			b += float(t.quality)
	for d in c.tools:
		if purchased_ids.has(d.id):
			b += float(d.quality)
	return b + _room_bonus("quality")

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
	## Qualité = base 1 + bonus global borné + bonus opérateur + palier d'établi.
	var emp := bench_operator(bench_id)
	var tier := bench_tier(bench_id)
	var emp_quality := float(emp.get("quality", 1.0)) if not emp.is_empty() else 1.0
	var qmod := 1.0 + global_quality_bonus() + employee_quality_bonus(emp_quality) + (float(tier.quality) - 1.0)
	return maxf(0.1, qmod)

func is_category_unlocked(cat: String) -> bool:
	if c.base_categories.has(cat):
		return true
	for t in c.trainings:
		if completed_trainings.has(t.id) and t.get("unlock_categories", []).has(cat):
			return true
	for d in c.tools:
		if purchased_ids.has(d.id) and d.get("unlock_categories", []).has(cat):
			return true
	return false

func is_device_unlocked(device: Dictionary) -> bool:
	return is_category_unlocked(str(device.category))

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
	var emp := _create_employee(role, "technician")
	employees.append(emp)
	ensure_all_techs_assigned()
	_notify()
	_toast("%s en poste" % role.name, "success")
	return true

func hire_cashier(role_id: String) -> bool:
	var role := _find_def(c.cashier_roles, role_id)
	if role.is_empty() or str(role.promote_from) != "":
		_toast("Ce rôle ne peut pas être embauché directement.", "warning")
		return false
	if hired_cashier_count() >= max_cashiers():
		_toast("Capacité d'accueil atteinte (caisse ou boutique).", "warning")
		return false
	var emp := _create_employee(role, "cashier")
	employees.append(emp)
	ensure_all_techs_assigned()
	_notify()
	_toast("%s en poste" % role.name, "success")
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
		"daily_wage": float(role.wage),
		"speed": float(role.speed) if is_tech else float(role.intake_speed),
		"quality": float(role.quality) if is_tech else 1.0,
		"assigned_bench": "",
	}

func _free_agent_employee() -> Dictionary:
	return {"id": FREE_AGENT, "role_id": "", "role_type": "technician", "name": "Vous", "daily_wage": 0.0, "speed": 1.0, "quality": 1.0, "assigned_bench": "bench_1"}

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
	if emp.is_empty() or str(emp.get("id", "")) == FREE_AGENT or str(emp.get("role_type", "technician")) != role_type:
		return false
	var list: Array = c.cashier_roles if role_type == "cashier" else c.tech_roles
	var current := _role_for_employee(emp)
	var target := _find_def(list, target_role_id)
	if target.is_empty() or str(target.get("promote_from", "")) != str(current.get("id", "")):
		_toast("Promotion indisponible.", "warning")
		return false
	var cost := float(target.get("promo_cost", 0.0))
	if money < cost:
		_toast("Fonds insuffisants pour cette promotion.", "warning")
		return false
	_add_money_no_notify(-cost)
	emp.role_id = target.id
	emp.name = target.name
	emp.daily_wage = float(target.wage)
	if role_type == "cashier":
		emp.speed = float(target.intake_speed)
		emp.quality = 1.0
	else:
		emp.speed = float(target.speed)
		emp.quality = float(target.quality)
	_notify()
	_toast("Promotion · %s · salaire %s/min" % [target.name, fmt_money(float(target.wage))], "success")
	return true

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
	if emp.is_empty() or str(emp.get("id", "")) == FREE_AGENT:
		return false
	_fire_employee(emp, "licenciement")
	_notify()
	return true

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

func slot_room_id(slot_id: String) -> String:
	## Pièce active d'un emplacement d'établi : les établis 1 à 3 sont hybrides dans
	## l'Accueil tant que l'Atelier n'est pas construit, puis basculent dans l'Atelier.
	var slot := slot_def(slot_id)
	if slot.is_empty():
		return ""
	var gating := str(slot.get("gating_room", ""))
	if slot.has("hybrid_local") and not unlocked_rooms.has("main_workshop"):
		return "reception"
	return gating

func slot_world_pos(slot_id: String) -> Vector2:
	## Position monde d'un emplacement : les établis 1 à 3 suivent la pièce active
	## (Accueil hybride ou Atelier) ; les autres gardent leur position monde d'origine.
	var slot := slot_def(slot_id)
	if slot.is_empty():
		return Vector2.ZERO
	if not slot.has("local"):
		return slot.pos
	var room_id := slot_room_id(slot_id)
	var room := room_def(room_id)
	var room_pos: Vector2 = room.get("pos", Vector2.ZERO)
	var local: Vector2 = slot.get("local", slot.get("pos", Vector2.ZERO))
	if room_id == "reception" and slot.has("hybrid_local"):
		local = slot.hybrid_local
	return room_pos + local

func slot_floor_y(slot_id: String) -> float:
	## Hauteur du sol de la pièce active d'un emplacement (Accueil de base à 0, autres à 0,11).
	return 0.0 if slot_room_id(slot_id) == "reception" else 0.11

func is_room_unlocked_for_slot(slot_id: String) -> bool:
	var slot := slot_def(slot_id)
	if slot.is_empty():
		return true
	var room_id := slot_room_id(slot_id)
	return room_id == "" or unlocked_rooms.has(room_id)

func purchase_workbench() -> bool:
	var slot := next_free_bench_slot()
	if slot.is_empty():
		_toast("Tous les emplacements d'établis sont occupés.", "warning")
		return false
	if bench_levels.size() >= max_benches():
		_toast("Capacité maximale d'établis atteinte : améliorez la boutique.", "warning")
		return false
	if not is_room_unlocked_for_slot(slot.id):
		_toast("Débloquez d'abord la pièce « %s »." % room_name(slot_room_id(slot.id)), "warning")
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
	# Priorite aux pieces interieures sur les parcelles exterieures ; l'Accueil de base
	# (niveau 0) n'est jamais annonce comme nouvelle piece.
	var fallback := {}
	for room in c.rooms:
		if int(room.shop_level) == shop_idx and str(room.id) != "reception":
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

func _fmt_effect_number(v: float) -> String:
	var s := fmt_num(v, 1)
	if s.ends_with(",0"):
		s = s.left(s.length() - 2)
	return s

func room_item_effects(room_id: String, item_id: String) -> Array:
	## Source unique des effets d'un module, pour le texte complet et les pastilles du HUD :
	## {kind, value, short, full}, dérivés de `content.room_bonuses` (module acheté une fois).
	var bonuses: Dictionary = c.room_bonuses.get(item_id, {})
	var out: Array = []
	if bonuses.has("instant_rep"):
		var rep_v := float(bonuses.instant_rep)
		out.append({"kind": "instant_rep", "value": rep_v, "short": "+%s" % _fmt_effect_number(rep_v), "full": "+%s réputation" % _fmt_effect_number(rep_v)})
	if bonuses.has("speed"):
		var sp_v := float(bonuses.speed) * 100.0
		out.append({"kind": "speed", "value": sp_v, "short": "+%s %%" % _fmt_effect_number(sp_v), "full": "+%s %% vitesse de réparation" % _fmt_effect_number(sp_v)})
	if bonuses.has("quality"):
		var qu_v := float(bonuses.quality) * 100.0
		out.append({"kind": "quality", "value": qu_v, "short": "+%s %%" % _fmt_effect_number(qu_v), "full": "+%s %% qualité de réparation" % _fmt_effect_number(qu_v)})
	if bonuses.has("satisfaction"):
		var sa_v := float(bonuses.satisfaction) * 100.0
		out.append({"kind": "satisfaction", "value": sa_v, "short": "+%s %%" % _fmt_effect_number(sa_v), "full": "+%s %% satisfaction" % _fmt_effect_number(sa_v)})
	if bonuses.has("patience"):
		var pa_v := float(bonuses.patience)
		out.append({"kind": "patience", "value": pa_v, "short": "+%s s" % _fmt_effect_number(pa_v), "full": "+%s s patience" % _fmt_effect_number(pa_v)})
	if bonuses.has("seats"):
		var seats := int(roundf(float(bonuses.seats)))
		out.append({"kind": "seats", "value": float(seats), "short": "+%d" % seats, "full": "+%d %s d'attente" % [seats, "place" if seats <= 1 else "places"]})
	if bonuses.has("reception_speed"):
		var rs_v := float(bonuses.reception_speed) * 100.0
		out.append({"kind": "reception_speed", "value": rs_v, "short": "+%s %%" % _fmt_effect_number(rs_v), "full": "+%s %% vitesse de réception" % _fmt_effect_number(rs_v)})
	if bonuses.has("contract_money"):
		var cm_v := float(bonuses.contract_money) * 100.0
		out.append({"kind": "contract_money", "value": cm_v, "short": "+%s %%" % _fmt_effect_number(cm_v), "full": "+%s %% revenus des contrats" % _fmt_effect_number(cm_v)})
	if bonuses.has("xp"):
		var xp_v := float(bonuses.xp) * 100.0
		out.append({"kind": "xp", "value": xp_v, "short": "+%s %%" % _fmt_effect_number(xp_v), "full": "+%s %% XP" % _fmt_effect_number(xp_v)})
	if out.is_empty():
		var fallback := str(room_item_def(room_id, item_id).get("effect", ""))
		out.append({"kind": "effect", "value": 0.0, "short": fallback, "full": fallback})
	return out

func room_unlock_issues(room_id: String) -> Array:
	var issues: Array = []
	var room := room_def(room_id)
	if room.is_empty() or unlocked_rooms.has(room_id):
		return issues
	if shop_level_index < int(room.get("shop_level", 0)):
		var req_name: String = c.shop_levels[int(room.shop_level)].name
		issues.append("Boutique « %s » requise (actuelle : « %s »)." % [req_name, current_shop().name])
	if level < int(room.get("player_level", 0)):
		issues.append("Niveau de joueur %d requis (actuel : %d)." % [int(room.get("player_level", 0)), level])
	if money < float(room.cost):
		issues.append("Il manque %s." % fmt_money(float(room.cost) - money))
	if reputation < float(room.rep):
		issues.append("Réputation %d requise (actuelle : %s)." % [int(room.rep), fmt_num(reputation, 1)])
	var req_room := str(room.get("required_room", ""))
	if req_room != "":
		if not unlocked_rooms.has(req_room):
			issues.append("Débloquez d'abord %s." % room_name(req_room))
		elif int(room.get("required_level", 0)) > 0 and get_room_progress(req_room) < int(room.required_level):
			issues.append("%s doit avoir %d équipements installés (%d/%d)." % [room_name(req_room), int(room.required_level), get_room_progress(req_room), int(room.required_level)])
	return issues

func room_benefit_tags(room_id: String) -> Array:
	## Avantages courts affichés dans la bande « AMÉLIORER » d'une pièce verrouillée : {kind, label}.
	var room := room_def(room_id)
	if room.is_empty():
		return []
	if room_id == "delivery_zone":
		return [{"kind": "contract_money", "label": "+%s toutes les %s · automatique" % [fmt_money(TycoonEconomy.delivery_income(0)), fmt_duration(TycoonEconomy.DELIVERY_INTERVAL)]}]
	if room_id.begins_with("parking_part_"):
		return [{"kind": "patience", "label": "+%s de patience par client" % fmt_duration(GameContent.PARKING_PATIENCE)}]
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
	var room := room_def(room_id)
	if room.is_empty():
		return []
	var out: Array = []
	var player_req := int(room.get("player_level", 0))
	if player_req > 0:
		out.append({"kind": "player_level", "value": float(player_req), "text": "NIV. JOUEUR %d" % player_req, "met": level >= player_req})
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
		var req_txt := "%s · %d ÉQUIP." % [room_name(req_room), req_level] if req_level > 0 else room_name(req_room)
		out.append({"kind": "room", "room_id": req_room, "name": room_name(req_room), "level": float(req_level), "text": req_txt, "met": req_met})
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
	if room_id == "main_workshop":
		room_items[room_id]["workbench"] = true
	ensure_all_techs_assigned()
	_promote_queue_customers()
	room_updated.emit(room_id)
	_notify()
	if room_id == "main_workshop":
		_toast("Pièce débloquée : %s — les réparations quittent l'Accueil." % room.name, "success")
	else:
		_toast("Pièce débloquée : %s." % room.name, "success")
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
	var bonus: Dictionary = c.room_bonuses.get(item.id, {})
	if bonus.has("instant_rep"):
		_add_rep_no_notify(float(bonus.instant_rep))
	_promote_queue_customers()
	var installed_id := str(item.id)
	room_updated.emit(room_id)
	room_item_installed.emit(room_id, installed_id)
	_notify()
	var effect_parts: Array = []
	for raw_eff in room_item_effects(room_id, str(item.id)):
		effect_parts.append(str((raw_eff as Dictionary).get("full", "")))
	_toast("Nouvel équipement : %s — %s." % [item.name, " · ".join(effect_parts)], "success")
	return true

# ───────────────────────────── Formations et outils ─────────────────────────────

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

# ───────────────────────────── Cadeau quotidien & récompenses de retour ─────────────────────────────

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

func dismiss_offline_report() -> bool:
	if last_offline_summary.is_empty():
		return false
	last_offline_summary = {}
	_pending_offline_text = ""
	return true

# ───────────────────────────── Opérations / avis / garantie ─────────────────────────────

func _add_money_no_notify(amount: float) -> void:
	var before := money
	money = max(0.0, money + amount)
	# Revenu net du jour : écart réellement crédité, remis à zéro au changement de jour.
	var today := _today_number()
	if today != day_income_day:
		day_income_day = today
		day_income = 0.0
	day_income += money - before

func satisfaction_ratio() -> float:
	return clampf(float(ops.get("satisfaction", 0.0)), 0.0, 1.0)

func current_day_income() -> float:
	## Revenu net du jour affiché au HUD : remis à zéro dès que le jour calendaire change.
	var today := _today_number()
	if today != day_income_day:
		day_income_day = today
		day_income = 0.0
	return day_income

func day_income_is_current() -> bool:
	return day_income_day == _today_number()

func total_wages(role_type: String = "") -> float:
	var total := 0.0
	for emp in employees:
		if role_type == "" or str(emp.get("role_type", "technician")) == role_type:
			total += float(emp.get("daily_wage", 0.0))
	return total

func _add_rep_no_notify(amount: float) -> void:
	reputation = TycoonEconomy.clamp_reputation(reputation + amount)

func player_level_speed_bonus() -> float:
	return TycoonEconomy.player_level_speed_bonus(level)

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
		if notify_level:
			var bonus_pct := int(round(player_level_speed_bonus() * 100.0))
			var level_title := ("NIVEAU MAXIMUM %d ATTEINT" % level) if player_level_is_maxed() else ("NIVEAU %d ATTEINT" % level)
			_toast_card(level_title, "Bonus permanent : +%d %% de vitesse de réparation." % bonus_pct, "+%d %%" % bonus_pct, "reward")

func _tick_warranty(delta: float) -> void:
	if int(ops.pending_warranty) <= 0:
		ops.warranty_timer = 0.0
		return
	ops.warranty_timer = float(ops.warranty_timer) - delta
	if float(ops.warranty_timer) <= 0.0:
		_resolve_warranty()

func _resolve_warranty() -> void:
	if int(ops.pending_warranty) <= 0:
		return
	ops.pending_warranty = int(ops.pending_warranty) - 1
	ops.satisfaction = clampf(float(ops.satisfaction) - TycoonEconomy.WARRANTY_SATISFACTION_LOSS, 0.0, 1.0)
	_add_rep_no_notify(-TycoonEconomy.WARRANTY_REP_PENALTY)
	ops.warranty_timer = TycoonEconomy.WARRANTY_DELAY if int(ops.pending_warranty) > 0 else 0.0
	_toast_card("RETOUR GARANTIE", "Un appareil est revenu sous garantie.", "−%s rép." % fmt_num(TycoonEconomy.WARRANTY_REP_PENALTY, 0), "warning")
	_notify()

func quality_factor(quality_mod: float) -> float:
	return TycoonEconomy.quality_factor(quality_mod)

func quality_rep_multiplier(quality_mod: float) -> float:
	return TycoonEconomy.quality_rep_multiplier(quality_mod)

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
		var modifier := repair_speed_multiplier(bench_id)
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
	## Paie les salaires ; si la caisse ne suffit pas, licencie le salaire le plus élevé
	## puis réessaie de payer les employés restants.
	while not employees.is_empty():
		var total := total_wages()
		if money >= total:
			_add_money_no_notify(-total)
			_toast_card("SALAIRES VERSÉS", "Les salaires de l'équipe ont été payés.", "−%s" % fmt_money(total), "info")
			_notify()
			return
		var most_expensive: Dictionary = {}
		var max_wage := -1.0
		for emp in employees:
			var wage := float(emp.daily_wage)
			if wage > max_wage:
				max_wage = wage
				most_expensive = emp
		if most_expensive.is_empty():
			return
		_fire_employee(most_expensive, "salaire impayé")
		_notify()

func estimated_profit_per_minute() -> float:
	var repair_net := 0.0
	for payment in _recent_repairs:
		repair_net += payment.y
	return TycoonEconomy.operating_profit(repair_net, total_wages(), delivery_level if unlocked_rooms.has("delivery_zone") else -1)

func _advance_clock(delta: float) -> void:
	shop_seconds += delta
	var changed := false
	while not _recent_repairs.is_empty() and _recent_repairs[0].x <= shop_seconds - 60.0:
		_recent_repairs.pop_front()
		changed = true
	if auto_light:
		var light := _shop_light()
		if time_of_day != light:
			time_of_day = light
			changed = true
	if changed:
		state_changed.emit()

func tick(delta: float) -> void:
	if delta <= 0.0 or c.is_empty():
		return
	_advance_clock(delta)
	_tick_customers(delta)
	_tick_spawn(delta)
	_tick_reception(delta)
	_tick_benches(delta)
	_tick_phone(delta)
	_tick_warranty(delta)
	_tick_contracts(delta)
	_tick_salaries(delta)
	_advance_deliveries(delta)

# ───────────────────────────── Actions système ─────────────────────────────

func set_time_of_day(mode: String) -> bool:
	if mode not in ["auto", "day", "dusk", "night"]:
		return false
	auto_light = mode == "auto"
	time_of_day = _shop_light() if auto_light else mode
	state_changed.emit()
	return true

func set_weather(id: String) -> bool:
	if not GameContent.weather_ids().has(id):
		return false
	if weather == id:
		return true
	weather = id
	state_changed.emit()
	var labels := {"clear": "Temps clair", "rain": "Pluie", "fog": "Brouillard", "storm": "Orage"}
	_toast("Météo : %s." % labels.get(id, "Temps clair"), "info")
	return true

func save_after_action() -> void:
	if not save_game():
		_toast("Action effectuée, mais la sauvegarde a échoué.", "warning")

func manual_save() -> bool:
	if save_game():
		_toast("Partie sauvegardée.", "success")
		return true
	_toast("Échec de la sauvegarde.", "warning")
	return false

func notify_autosave_failure() -> void:
	_toast("Échec de la sauvegarde automatique : vérifiez l'espace disque.", "warning")

func new_game() -> bool:
	start_fresh(true)
	return true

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
				job.erase("material_cost")
				job.erase("state")
				if not _has_valid_quality_snapshot(job):
					job["quality_mod"] = repair_quality_modifier(bid)
		var cjob = bench_completed.get(bid)
		if cjob != null:
			if typeof(cjob) != TYPE_DICTIONARY or not valid_customer_ids.has(cjob.get("customer_id", "")) or device_by_id(str(cjob.get("device_id", ""))).is_empty():
				bench_completed[bid] = null
			else:
				var cjob_dev := device_by_id(str(cjob.get("device_id", "")))
				var cjob_price := float(cjob.get("price", 0.0))
				if cjob_price <= 0.0:
					cjob_price = float(cjob_dev.get("price", 10.0))
				cjob["price"] = maxf(0.0, cjob_price)
				var cjob_quoted := float(cjob.get("quoted", 0.0))
				cjob["quoted"] = maxf(0.0, cjob_quoted if cjob_quoted > 0.0 else cjob_price)
				cjob.erase("material_cost")
				cjob.erase("state")
				if not _has_valid_quality_snapshot(cjob):
					cjob["quality_mod"] = repair_quality_modifier(bid)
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
	if elapsed <= 0.0:
		return false
	# La boutique reprend à son heure de fermeture. Les recettes anciennes
	# sortent de la fenêtre glissante même lors d'une reprise sans rechargement.
	for i in _recent_repairs.size():
		_recent_repairs[i].x -= elapsed
	while not _recent_repairs.is_empty() and _recent_repairs[0].x <= shop_seconds - 60.0:
		_recent_repairs.pop_front()
	var staffed := staffed_bench_count()
	var reward := TycoonEconomy.offline_rewards(elapsed, staffed)
	var capped := minf(elapsed, TycoonEconomy.OFFLINE_CAP_SECONDS)
	# Les échéances des contrats actifs s'écoulent d'abord pendant l'absence :
	# un contrat expiré ne peut plus être validé par les réparations hors ligne.
	var contracts_advanced := not contracts_active.is_empty()
	_tick_contracts(elapsed)
	var money_before := money
	var trips := _advance_deliveries(capped, true)
	if reward.is_empty() and trips == 0:
		# La fraction de tournée déjà parcourue doit aussi survivre à la reprise.
		return contracts_advanced or unlocked_rooms.has("delivery_zone")
	var repairs := int(reward.get("repairs", 0))
	var rep_before := reputation
	var xp_before := xp
	var level_before := level
	var contracts_before := contracts_completed.size()
	for _i in repairs:
		repairs_completed += 1
		clients_served += 1
		_report_contract_progress("")
	var offline_contracts := contracts_completed.size() - contracts_before
	if repairs > 0:
		_add_money_no_notify(float(reward.money))
		_add_rep_no_notify(float(reward.reputation))
		_add_xp_no_notify(int(reward.xp), false)
	var offline_money := maxf(0.0, money - money_before)
	var offline_rep := maxf(0.0, reputation - rep_before)
	var offline_xp := maxi(0, xp - xp_before)
	last_offline_summary = {
		"away_seconds": elapsed,
		"deliveries": trips, "delivery_money": TycoonEconomy.delivery_income(delivery_level, trips),
		"repairs": repairs, "clients": repairs, "money": offline_money, "reputation": offline_rep,
		"contracts": offline_contracts, "xp": offline_xp, "elapsed": capped, "staffed_benches": staffed,
	}
	var duration := fmt_duration(capped)
	var level_suffix := ""
	if level > level_before:
		var offline_bonus_pct := int(round(player_level_speed_bonus() * 100.0))
		level_suffix = " · Niveau %d%s (+%d %% vitesse)" % [level, " max" if player_level_is_maxed() else "", offline_bonus_pct]
	_pending_offline_text = "Hors ligne (%s) : %s · +%s · +%s rép. · +%d XP%s" % [duration, _plur(repairs, "réparation"), fmt_money(offline_money), fmt_num(offline_rep, 1), offline_xp, level_suffix]
	if trips > 0:
		_pending_offline_text += " · " + _plur(trips, "livraison")
	offline_report.emit(_pending_offline_text)
	return true

func boot() -> void:
	_loaded_with_changes = false
	_pending_offline_text = ""
	var ok := load_game()
	if ok:
		if _save_locked_for_unreadable_save:
			# Copie de secours en mémoire : l'original illisible n'est pas réécrit avant le choix du joueur.
			game_reset.emit()
			state_changed.emit()
			save_recovery_required.emit(_save_recovery_kind, _unreadable_save_copy_path)
			return
		var write_failed := false
		if _loaded_with_changes and not flush_loaded_changes():
			if _save_locked_for_failed_migration:
				# Migration impossible : l'original restauré reste protégé de l'autosave.
				start_fresh(false)
				_toast("Sauvegarde incompatible : original conservé, sauvegarde désactivée.", "warning")
				return
			# Échec d'écriture hors migration : la partie chargée reste en mémoire.
			write_failed = true
		game_reset.emit()
		if write_failed:
			_toast("Échec de l'écriture de la sauvegarde : la partie chargée reste en mémoire.", "warning")
		elif _pending_offline_text != "":
			_toast(_pending_offline_text, "reward")
		else:
			_toast("Partie chargée.", "info")
	else:
		if _save_locked_for_unreadable_save:
			# Sauvegarde illisible sans copie valide : partie neuve en mémoire, sauvegarde verrouillée.
			start_fresh(false, false)
			save_recovery_required.emit(_save_recovery_kind, _unreadable_save_copy_path)
			return
		start_fresh(false, false)
		if _save_locked_for_failed_migration:
			_toast("Sauvegarde incompatible : original conservé, sauvegarde désactivée.", "warning")

# ───────────────────────────── Menu : délégation à GameMenus ─────────────────────────────

var _menus: GameMenus

func get_menu_rows(tab: String) -> Array:
	if _menus == null:
		_menus = GameMenus.new(self)
	return _menus.get_menu_rows(tab)

func get_room_staff_rows(room_id: String) -> Array:
	## Personnel de la pièce (embauche, promotion, licenciement), affiché dans sa fiche.
	if _menus == null:
		_menus = GameMenus.new(self)
	return _menus.room_staff_rows(room_id)
