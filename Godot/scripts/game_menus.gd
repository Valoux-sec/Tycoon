class_name GameMenus
extends RefCounted
## Construit les lignes des 5 onglets du menu et le personnel d'une pièce (fiche pièce)
## à partir de l'état de TycoonGame. Le HUD consomme ces lignes sans recalculer d'économie.

var game

# Libellés courts des tuiles ; le titre complet reste dans la fiche de sélection.
const TILES := {
	"training_training_android": ["Mobile", "phone"],
	"training_training_tablette": ["Tablette", "tablet"],
	"training_training_console": ["Console", "gamepad"],
	"training_training_pc": ["PC", "monitor"],
	"tool_tool_screwdriver": ["Tournevis", "tab_tools"],
	"tool_tool_multimeter": ["Multimètre", "bolt"],
	"tool_tool_soldering": ["Soudure", "machine"],
	"tool_tool_microscope": ["Microscope", "room_lab"],
	"tool_tool_screen_lab": ["Écrans", "monitor"],
	"tool_tool_micro_lab": ["Micro", "gear"],
	"contract_start": ["Départ", "tab_contracts"],
	"contract_tablets": ["École", "tablet"],
	"contract_gamers": ["Tournoi", "star"],
	"contract_business": ["Parc PC", "monitor"],
	"contract_prestige": ["Prestige", "room_premium_lab"],
}

func _init(host) -> void:
	game = host

func _action_row(key: String, title: String, subtitle: String, price: String, action: Callable, can_act: bool, reason: String = "", opts: Dictionary = {}) -> Dictionary:
	return {
		"type": "row", "key": key, "title": title, "subtitle": subtitle, "price": price,
		"cost": float(opts.get("cost", 0.0)), "state": "action", "button": str(opts.get("button", "OK")), "can_act": can_act,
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
		"tools": return _rows_tools()
		"contracts": return _rows_contracts()
		"system": return _rows_system()
	return []

static func suggested_key(rows: Array) -> String:
	# Sélection explicite prioritaire dans le HUD. Sinon, proposer le moins cher
	# des achats possibles, ou montrer le prochain objectif si le budget est serré.
	var best := ""
	var rank := INF
	var cost := INF
	for row in rows:
		if row.get("type") != "row":
			continue
		var priority := 4
		if row.has("contract_id"):
			priority = 0
		elif row.get("can_act", false):
			priority = 1
		elif row.get("state") == "action":
			priority = 2
		elif row.get("status") == "Bloqué":
			priority = 3
		var amount := float(row.get("cost", 0))
		if priority < rank or (priority == rank and amount < cost):
			rank = priority
			cost = amount
			best = str(row.key)
	return best

static func tile_info(key: String) -> Array:
	if key.begins_with("bench_upgrade_"):
		return ["N° " + key.get_slice("_", 3), "tab_workbenches"]
	if key == "bench_buy":
		return ["Ajouter", "cross"]
	if key == "bench_max":
		return ["Expert", "check"]
	if key.begins_with("contract_"):
		key = key.trim_prefix("contract_active_") if key.begins_with("contract_active_") else key.trim_prefix("contract_")
	return TILES.get(key, ["Boutique", "tab_shop"])

func room_staff_rows(room_id: String) -> Array:
	## Personnel de la pièce, dans sa fiche comme les modules : accueil & caissiers dans
	## l'Accueil, techniciens dans l'Atelier principal. Tant que l'Atelier n'est pas
	## construit, les établis 1 à 3 sont hybrides dans l'Accueil : les techniciens s'y
	## embauchent aussi.
	match room_id:
		"reception":
			var rows: Array = _rows_staff_cashiers()
			if not game.unlocked_rooms.has("main_workshop"):
				rows.append_array(_rows_staff_technicians(true))
			return rows
		"main_workshop":
			return _rows_staff_technicians(false)
	return []

func _missing_reason(cost: float, rep_req: float) -> String:
	var parts: Array = []
	if game.money < cost:
		parts.append("Fonds insuffisants")
	if game.reputation < rep_req:
		parts.append("réputation insuffisante (%d requise)" % int(rep_req))
	if parts.is_empty():
		return ""
	return " et ".join(parts) + "."

func _quality_delta_text(bonus: float) -> String:
	## Contribution réelle à la qualité (base 1,00) : +8 %, -3 %, etc.
	var pct := int(round(bonus * 100.0))
	if pct == 0:
		return "qualité normale"
	return "qualité %s%d %%" % ["+" if pct > 0 else "-", absi(pct)]

func _unlock_text(def: Dictionary) -> String:
	var cats: Array = def.get("unlock_categories", [])
	return "" if cats.is_empty() else "Débloque : %s" % ", ".join(cats)

func _wage_total_label(role_type: String) -> String:
	var total: float = game.total_wages(role_type)
	return ("TOTAL : -%s/min" % game.fmt_money(total)) if total > 0.0 else "TOTAL : 0 €/min"

func _rows_shop() -> Array:
	var rows: Array = []
	var cur: Dictionary = game.current_shop()
	rows.append(_info_row("%s — niveau %d / %d" % [cur.name, game.shop_level_index + 1, game.c.shop_levels.size()], "%s · %s · %s · %s d'attente" % [game._plur(int(cur.max_benches), "établi"), game._plur(game.max_technicians(), "technicien"), game._plur(game.max_cashiers(), "caissier"), game._plur(game.active_seats(), "place")]))
	var nxt: Dictionary = game.next_shop()
	if not nxt.is_empty():
		var unlocked_room: Dictionary = game.get_room_unlocked_at_shop(game.shop_level_index + 1)
		var nxt_seats: int = game.active_seats_for_shop(nxt)
		var nxt_cashiers := mini(int(nxt.max_cashiers), int(game.cash_desk().max_cashiers))
		var nxt_tech_cap: int = game.max_technicians_for_shop(nxt)
		var subtitle := "%s · %s · %s · %s" % [game._plur(int(nxt.max_benches), "établi"), game._plur(nxt_tech_cap, "technicien"), game._plur(nxt_cashiers, "caissier"), game._plur(nxt_seats, "place")]
		if not unlocked_room.is_empty():
			subtitle = "%s (achat séparé) · %s" % [unlocked_room.name, subtitle]
		var can_act: bool = game.money >= float(nxt.cost) and game.reputation >= float(nxt.rep)
		var reason := "Réputation requise · %d" % int(nxt.rep) if game.reputation < float(nxt.rep) else "Fonds insuffisants."
		rows.append(_action_row("shop_upgrade", str(nxt.name), subtitle, game.fmt_money(float(nxt.cost)), Callable(game, "upgrade_shop"), can_act, reason, {"button": "AMÉLIORER"}))
	return rows

func _rows_workbenches() -> Array:
	var rows: Array = []
	rows.append(_section("ÉTABLIS (%d / %d max)" % [game.bench_levels.size(), game.max_benches()]))
	var next_slot: Dictionary = game.next_free_bench_slot()
	var new_cost := float(game.c.new_bench_cost)
	var finished := PackedStringArray()
	for slot in game.c.bench_slots:
		var sid := str(slot.id)
		if game.bench_levels.has(sid):
			var lvl: int = game.bench_tier_index(sid)
			var nxt: Dictionary = game.next_bench_tier(sid)
			if nxt.is_empty():
				finished.append(sid.trim_prefix("bench_"))
			else:
				var cost := float(nxt.cost)
				var sub := "Niv. %d → %d · vitesse ×%s · %s" % [lvl + 1, lvl + 2, game.fmt_num(float(nxt.speed), 2), _quality_delta_text(float(nxt.quality) - 1.0)]
				rows.append(_action_row("bench_upgrade_" + sid, "%s → %s" % [slot.label, nxt.name], sub, game.fmt_money(cost), Callable(game, "upgrade_workbench").bind(sid), game.money >= cost, "Fonds insuffisants.", {"button": "AMÉLIORER", "cost": cost}))
		elif not next_slot.is_empty() and sid == str(next_slot.id):
			if game.bench_levels.size() >= game.max_benches():
				rows.append(_locked_row("bench_buy", "Nouvel établi basique", "Agrandissez la boutique pour ajouter un établi.", game.fmt_money(new_cost), "Bloqué"))
			else:
				var active_room_id: String = game.slot_room_id(sid)
				var active_room: Dictionary = game.room_def(active_room_id)
				var room_ok: bool = game.is_room_unlocked_for_slot(sid)
				var sub := "Pièce : %s" % str(active_room.get("name", active_room_id))
				var can_act: bool = room_ok and game.money >= new_cost
				var reason := "Débloquez d'abord la pièce « %s »." % str(active_room.get("name", active_room_id)) if not room_ok else "Fonds insuffisants."
				rows.append(_action_row("bench_buy", "Nouvel établi basique", sub, game.fmt_money(new_cost), Callable(game, "purchase_workbench"), can_act, reason, {"button": "ACHETER", "cost": new_cost}))
	if not finished.is_empty():
		var tier: Dictionary = game.c.bench_tiers.back()
		var title: String = game._plur(finished.size(), "établi") + " au niveau maximum"
		if finished.size() < game.bench_levels.size():
			title += " · n° " + ", ".join(finished)
		var detail := "%s · vitesse ×%s · %s" % [tier.name, game.fmt_num(float(tier.speed), 2), _quality_delta_text(float(tier.quality) - 1.0)]
		rows.append(_locked_row("bench_max", title, detail, "", "Niveau max"))
	return rows

func _quality_percent(quality: float) -> String:
	var pct := int(round(game.employee_quality_bonus(quality) * 100.0))
	return ("%+d %%" % pct) if pct != 0 else "0 %"

func _chain_rows(rows: Array, emp: Dictionary, role_type: String, ordinal: int = 1) -> void:
	## Une seule carte par employé : promotion (ou grade max) et licenciement regroupés.
	var list: Array = game.c.cashier_roles if role_type == "cashier" else game.c.tech_roles
	var role: Dictionary = game._role_for_employee(emp)
	var nxt: Dictionary = game._next_role(list, str(role.id))
	var prefix := "cashier_" if role_type == "cashier" else "tech_"
	var eid := str(emp.id)
	var wage: String = game.fmt_money(float(emp.daily_wage))
	var speed: String = "×" + game.fmt_num(float(emp.speed), 2)
	var detail := "Vitesse " + speed
	if not nxt.is_empty():
		var new_speed := float(nxt.intake_speed) if role_type == "cashier" else float(nxt.speed)
		detail += " → ×" + game.fmt_num(new_speed, 2)
		wage += " → " + game.fmt_money(float(nxt.wage))
	if role_type != "cashier":
		detail += "\nQualité " + _quality_percent(float(emp.quality))
		if not nxt.is_empty():
			detail += " → " + _quality_percent(float(nxt.quality))
	elif not nxt.is_empty():
		detail += "\nAppels ×%s → ×%s" % [game.fmt_num(1.0 + float(role.phone_bonus), 2), game.fmt_num(1.0 + float(nxt.phone_bonus), 2)]
	var sub := "Salaire %s/min · %s" % [wage, detail]
	var who := "%s n°%d" % [role.name, ordinal]
	var fire_sub := "Salaire %s/min · libère son poste" % game.fmt_money(float(emp.daily_wage))
	if role_type != "cashier":
		fire_sub = "Salaire %s/min · libère son établi" % game.fmt_money(float(emp.daily_wage))
		if game.hired_tech_count() <= 1:
			fire_sub += " et rappelle le gérant gratuit"
	var row: Dictionary
	if not nxt.is_empty():
		var promo_cost := float(nxt.promo_cost)
		row = _action_row(prefix + "promo_" + eid, "%s → %s" % [who, nxt.name], sub, game.fmt_money(promo_cost), Callable(game, "promote_" + role_type).bind(str(nxt.id), eid), game.money >= promo_cost, "Fonds insuffisants.", {"button": "PROMOUVOIR"})
		row["maxed"] = false
	else:
		row = {
			"type": "row", "key": prefix + "max_" + eid, "title": who, "subtitle": sub,
			"price": "", "state": "action", "button": "GRADE MAX", "can_act": false, "reason": "",
			"action": Callable(), "active": false, "danger": false, "no_autosave": false, "maxed": true,
		}
	row["employee_card"] = true
	row["detail"] = detail
	row["wage_label"] = wage + "/min"
	row["ordinal"] = ordinal
	row["grade"] = str(role.name)
	row["emp_category"] = role_type
	row["wage"] = float(emp.daily_wage)
	row["employee_id"] = eid
	row["secondary_key"] = prefix + "fire_" + eid
	row["secondary_title"] = "Licencier — %s" % who
	row["secondary_subtitle"] = fire_sub
	row["secondary_button"] = "LICENCIER"
	row["secondary_danger"] = true
	row["secondary_action"] = Callable(game, "fire_employee").bind(eid)
	row["secondary_no_autosave"] = false
	rows.append(row)

func _rows_staff_technicians(hybrid: bool = false) -> Array:
	## Techniciens : cartes des employés (promotion + licenciement) et carte d'embauche.
	var rows: Array = []
	var tech_cap: int = game.max_technicians()
	rows.append(_section("TECHNICIENS (%d / %d) · %s" % [game.hired_tech_count(), tech_cap, _wage_total_label("technician")]))
	if hybrid:
		rows.append(_info_row("Établis hybrides dans l'Accueil", "Les établis 1 à 3 et leurs techniciens rejoignent l'Atelier principal quand il est construit."))
	var tech_ord := 0
	for emp in game.tech_employees():
		tech_ord += 1
		_chain_rows(rows, emp, "technician", tech_ord)
	var base_tech: Dictionary = game._base_role(game.c.tech_roles)
	var base_meta := {"wage": float(base_tech.wage), "emp_category": "technician", "hired": game.hired_tech_count(), "cap": tech_cap}
	if game.hired_tech_count() >= tech_cap:
		var tech_locked := _locked_row("tech_hire", str(base_tech.name), "Limite de techniciens atteinte pour ce niveau de boutique.", "", "Complet")
		tech_locked.merge(base_meta)
		rows.append(tech_locked)
	elif game.hired_tech_count() >= game.bench_levels.size():
		var tech_locked2 := _locked_row("tech_hire", str(base_tech.name), "Tous les établis sont occupés : achetez un établi.", "", "Bloqué")
		tech_locked2.merge(base_meta)
		rows.append(tech_locked2)
	else:
		var sub := "Salaire %s/min · %s" % [game.fmt_money(float(base_tech.wage)), game._plur(game.bench_levels.size() - game.hired_tech_count(), "établi libre", "établis libres")]
		if game.hired_tech_count() == 0:
			sub += " · remplace le gérant gratuit"
		var tech_hire := _action_row("tech_hire", str(base_tech.name), sub, "", Callable(game, "hire_technician").bind(str(base_tech.id)), true, "", {"button": "EMBAUCHER"})
		tech_hire.merge(base_meta)
		rows.append(tech_hire)
	return rows

func _rows_staff_cashiers() -> Array:
	## Accueil & caissiers : amélioration de la caisse, cartes des employés et embauche.
	var rows: Array = []
	rows.append(_section("ACCUEIL & CAISSIERS (%d / %d) · %s" % [game.hired_cashier_count(), game.max_cashiers(), _wage_total_label("cashier")]))
	var nxt_desk: Dictionary = game.next_cash_desk()
	if nxt_desk.is_empty():
		rows.append(_locked_row("desk_max", str(game.cash_desk().name), "La caisse est au niveau maximum.", "", "Niveau max"))
	else:
		var can_act: bool = game.money >= float(nxt_desk.cost) and game.reputation >= float(nxt_desk.rep)
		var reason := _missing_reason(float(nxt_desk.cost), float(nxt_desk.rep))
		var desk_cap := mini(int(nxt_desk.max_cashiers), int(game.current_shop().max_cashiers))
		var sub := "%d accueil%s max · réception ×%s · appels ×%s" % [desk_cap, "s" if desk_cap > 1 else "", game.fmt_num(float(nxt_desk.intake_speed), 2), game.fmt_num(1.0 + float(nxt_desk.phone_bonus), 2)]
		rows.append(_action_row("desk_upgrade", "Accueil → %s" % nxt_desk.name, sub, "Rép. %d · %s" % [int(nxt_desk.rep), game.fmt_money(float(nxt_desk.cost))], Callable(game, "upgrade_cash_desk"), can_act, reason, {"button": "AMÉLIORER", "cost": nxt_desk.cost}))
	var cash_ord := 0
	for emp in game.cashier_employees():
		cash_ord += 1
		_chain_rows(rows, emp, "cashier", cash_ord)
	var base_cashier: Dictionary = game._base_role(game.c.cashier_roles)
	var cash_meta := {"wage": float(base_cashier.wage), "emp_category": "cashier", "hired": game.hired_cashier_count(), "cap": game.max_cashiers()}
	if game.hired_cashier_count() >= game.max_cashiers():
		var cash_locked := _locked_row("cashier_hire", str(base_cashier.name), "Capacité d'accueil atteinte (caisse ou boutique).", "", "Complet")
		cash_locked.merge(cash_meta)
		rows.append(cash_locked)
	else:
		var cash_hire := _action_row("cashier_hire", str(base_cashier.name), "Salaire %s/min · accueille les clients et encaisse" % game.fmt_money(float(base_cashier.wage)), "", Callable(game, "hire_cashier").bind(str(base_cashier.id)), true, "", {"button": "EMBAUCHER"})
		cash_hire.merge(cash_meta)
		rows.append(cash_hire)
	return rows

func _rows_tools() -> Array:
	var rows: Array = []
	rows.append(_section("FORMATIONS"))
	for t in game.c.trainings:
		var sub := "+%d %% vitesse · +%d %% qualité" % [int(round(float(t.speed) * 100.0)), int(round(float(t.quality) * 100.0))]
		var t_unlock := _unlock_text(t)
		if t_unlock != "":
			sub += " · " + t_unlock
		if game.completed_trainings.has(t.id):
			rows.append(_locked_row("training_" + str(t.id), t.name, sub, "", "Validée"))
		elif not game.training_prereqs_met(t):
			rows.append(_locked_row("training_" + str(t.id), t.name, "%s · Requiert : %s" % [sub, game._prereq_names(t.req)], "Prix : %s" % game.fmt_money(float(t.cost)), "Bloqué"))
		else:
			rows.append(_action_row("training_" + str(t.id), t.name, sub, game.fmt_money(float(t.cost)), Callable(game, "complete_training").bind(str(t.id)), game.money >= float(t.cost), "Fonds insuffisants.", {"button": "SE FORMER", "cost": t.cost}))
	rows.append(_section("OUTILS"))
	for d in game.c.tools:
		var sub := "+%d %% vitesse · +%d %% qualité" % [int(round(float(d.speed) * 100.0)), int(round(float(d.quality) * 100.0))]
		var d_unlock := _unlock_text(d)
		if d_unlock != "":
			sub += " · " + d_unlock
		if game.purchased_ids.has(d.id):
			rows.append(_locked_row("tool_" + str(d.id), d.name, sub, "", "Possédé"))
		elif not game._prereqs_met(d.req):
			rows.append(_locked_row("tool_" + str(d.id), d.name, "%s · Requiert : %s" % [sub, game._prereq_names(d.req)], "Prix : %s" % game.fmt_money(float(d.cost)), "Bloqué"))
		else:
			rows.append(_action_row("tool_" + str(d.id), d.name, sub, game.fmt_money(float(d.cost)), Callable(game, "purchase_tool").bind(str(d.id)), game.money >= float(d.cost), "Fonds insuffisants.", {"button": "ACHETER", "cost": d.cost}))
	return rows

static func active_contract_text(host, def: Dictionary, data: Dictionary) -> String:
	return "%s · Progression %d/%d · Reste : %s" % [def.description, int(data.progress), int(def.required), host.fmt_duration(float(data.remaining))]

func _rows_contracts() -> Array:
	## Mission unique : les contrats. Trois récompenses : argent, réputation, XP.
	var rows: Array = []
	var active_rows: Array = []
	var available: Array = []
	var locked: Array = []
	for def in game.c.contracts:
		var cid := str(def.id)
		if game.contracts_completed.has(cid):
			continue
		var reward := TycoonEconomy.contract_reward(def, game._room_bonus("contract_money"))
		var reward_txt := "Récompense : %s · +%d rép. · +%d XP" % [game.fmt_money(float(reward.money)), int(round(float(reward.rep))), int(reward.xp)]
		if game.contracts_active.has(cid):
			var data: Dictionary = game.contracts_active[cid]
			var row := _locked_row("contract_active_" + cid, str(def.title), active_contract_text(game, def, data), reward_txt, "En cours")
			row["contract_id"] = cid
			row["contract_progress"] = int(data.progress)
			row["contract_required"] = int(def.required)
			active_rows.append(row)
		elif not game.contract_prereqs_met(def):
			locked.append(_locked_row("contract_" + cid, def.title, "%s · Requiert : %s" % [def.description, game._prereq_names(def.req)], "%s · Rép. %d" % [reward_txt, int(def.rep_req)], "Bloqué"))
		else:
			var sub := "%s · Durée : %s · %s" % [def.description, game.fmt_duration(float(def.time)), reward_txt]
			available.append(_action_row("contract_" + cid, def.title, sub, "", Callable(game, "start_contract").bind(cid), game.reputation >= float(def.rep_req), "Réputation insuffisante (%s/%d)." % [game.fmt_num(game.reputation, 1), int(def.rep_req)], {"button": "ACTIVER"}))
	rows.append_array(active_rows)
	rows.append_array(available)
	rows.append_array(locked)
	if active_rows.is_empty() and available.is_empty() and locked.is_empty():
		rows.append(_info_row("Tous les contrats sont terminés", "Votre atelier a honoré toutes ses missions."))
	return rows

func _rows_system() -> Array:
	var rows: Array = []
	rows.append(_section("LUMIÈRE"))
	rows.append(_action_row("sys_auto", "Cycle automatique", "", "", Callable(game, "set_time_of_day").bind("auto"), true, "", {"button": "AUTO", "active": game.auto_light}))
	rows.append(_action_row("sys_day", "Ambiance de jour", "Éclairage clair", "Jour", Callable(game, "set_time_of_day").bind("day"), true, "", {"button": "JOUR", "active": not game.auto_light and game.time_of_day == "day"}))
	rows.append(_action_row("sys_dusk", "Ambiance crépuscule", "Éclairage orange et violet", "Crépuscule", Callable(game, "set_time_of_day").bind("dusk"), true, "", {"button": "CRÉPUSCULE", "active": not game.auto_light and game.time_of_day == "dusk"}))
	rows.append(_action_row("sys_night", "Ambiance de nuit", "Éclairage bleu sombre", "Nuit", Callable(game, "set_time_of_day").bind("night"), true, "", {"button": "NUIT", "active": not game.auto_light and game.time_of_day == "night"}))
	rows.append(_section("MÉTÉO"))
	for def in game.c.weathers:
		var wid := str(def.id)
		rows.append(_action_row("sys_" + wid, str(def.label), str(def.description), "", Callable(game, "set_weather").bind(wid), true, "", {"button": str(def.button), "active": game.weather == wid}))
	return rows
