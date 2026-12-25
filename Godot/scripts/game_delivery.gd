extends "res://scripts/game_reception.gd"
## Une seule horloge pour l'encaissement, le camion en 3D et le compte à rebours.

func delivery_next_cost() -> float:
	if delivery_level + 1 >= GameContent.DELIVERY_TIERS.size():
		return 0.0
	return float(GameContent.DELIVERY_TIERS[delivery_level + 1].cost)

func can_upgrade_delivery() -> bool:
	var price := delivery_next_cost()
	return unlocked_rooms.has("delivery_zone") and price > 0.0 and money >= price

func upgrade_delivery() -> bool:
	if not can_upgrade_delivery():
		return false
	_add_money_no_notify(-delivery_next_cost())
	delivery_level += 1
	_notify()
	_toast("Livraisons · %s par camion" % fmt_money(TycoonEconomy.delivery_income(delivery_level)), "success")
	return true

func _advance_deliveries(delta: float, offline: bool = false) -> int:
	if not unlocked_rooms.has("delivery_zone") or delta <= 0.0:
		return 0
	delivery_elapsed += delta
	if delivery_elapsed < TycoonEconomy.DELIVERY_INTERVAL:
		return 0
	var trips := floori(delivery_elapsed / TycoonEconomy.DELIVERY_INTERVAL)
	delivery_elapsed = fposmod(delivery_elapsed, TycoonEconomy.DELIVERY_INTERVAL)
	if offline:
		trips = mini(trips, TycoonEconomy.OFFLINE_MAX_DELIVERIES)
	var earned := TycoonEconomy.delivery_income(delivery_level, trips)
	_add_money_no_notify(earned)
	if not offline:
		delivery_paid.emit(earned)
		_notify()
	return trips
