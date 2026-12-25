extends "res://scripts/game_save.gd"
## Contrats de TycoonGame : catalogue, prérequis, activation, progression, récompenses et expiration.

func contract_by_id(id: String) -> Dictionary:
	return _find_def(c.contracts, id)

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
	var reward := TycoonEconomy.contract_reward(def, _room_bonus("contract_money"))
	_add_money_no_notify(float(reward.money))
	_add_rep_no_notify(float(reward.rep))
	_add_xp_no_notify(int(reward.xp))
	_toast_card("CONTRAT TERMINÉ", "%s · +%d rép. · +%d XP." % [def.title, int(reward.rep), int(reward.xp)], "+%s" % fmt_money(float(reward.money)), "reward")
	_notify()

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

# ───────────────────────────── Contrat avec la simulation (implémenté dans game.gd) ─────────────────────────────
# Déclaré ici pour que ce module appelle ces méthodes directement, sans call() dynamique.

func _prereqs_met(_reqs: Array) -> bool:
	return false

func _prereq_names(_reqs: Array) -> String:
	return ""

func _room_bonus(_stat: String) -> float:
	return 0.0

func _add_money_no_notify(_amount: float) -> void:
	pass

func _add_rep_no_notify(_amount: float) -> void:
	pass

func _add_xp_no_notify(_amount: int, _notify_level: bool = true) -> void:
	pass
