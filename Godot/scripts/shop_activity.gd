extends RefCounted
## Circulation ambiante. Les visiteurs ne réservent ni siège ni poste de travail.
## Les parcours intérieurs empruntent la même navigation que les techniciens.

const TURN_RADIUS := 1.8
const TURN_X := -3.60
const TURN_Z := -1.65
const ROAD_LENGTH := 26.4
const BEND := TURN_RADIUS * PI * 0.5
const TRIP := ROAD_LENGTH + BEND
var walkers := {}
var truck: Node3D
var wheels: Array[Node3D] = []
var package: Node3D
var _receipt: Label3D
var _receipt_time := 0.0

func sync(world) -> void:
	var open: Dictionary = world.game.unlocked_rooms
	var routes := {}
	# Le magasinier dessert uniquement les zones reliées. Une boucle locale
	# reste possible pendant les premières constructions.
	var stock: Array[Vector3] = []
	for room_id in ["main_workshop", "laboratory", "premium_lab", "storage"]:
		if not open.has(room_id):
			continue
		var center: Vector2 = world.game.room_def(room_id).pos
		for offset in [Vector2(-1.6, -0.75), Vector2(2.4, 0.45)]:
			var point := _free_stop(world, center + offset)
			stock.append(point)
	if not stock.is_empty():
		routes["Stock"] = [stock, "tech", 16, false, false]
	if open.has("showroom"):
		var visits := [Vector3(-3.55, 0.11, 16.65), Vector3(3.55, 0.11, 15.55)]
		if open.has("storage"):
			visits.append(Vector3(0, 0.11, 10.55))
		routes["Exposition"] = [visits, "pedestrian", 29, true, false]
	for rid in ["office", "break_room"]:
		if not open.has(rid):
			continue
		var base: Vector2 = world.game.room_def(rid).pos
		var tour := [_free_stop(world, base + Vector2(-2.55, 0.3)), _free_stop(world, base + Vector2(2.0, 1.25))]
		if rid == "office" and open.has("break_room"):
			tour.append(_free_stop(world, Vector2(10.3, 24.5)))
		elif rid == "office" and open.has("showroom"):
			tour.append(_free_stop(world, Vector2(0, 18.2)))
		elif rid == "break_room" and open.has("premium_lab"):
			tour.append(_free_stop(world, Vector2(14, 17.45)))
		routes[rid] = [tour, "pedestrian", 7 if rid == "office" else 11, rid == "office", false]
	# Les piétons des parkings suivent les bandes peintes, hors du trafic du quai.
	if open.has("parking_part_1"):
		routes["Parking1"] = [[Vector3(-28.5, 0.12, 2.25), Vector3(-25.5, 0.12, 2.25), Vector3(-25.5, 0.12, -3.2), Vector3(-25.5, 0.12, 2.25)], "pedestrian", 21, false, true]
	if open.has("parking_part_2"):
		routes["Parking2"] = [[Vector3(-13.0, 0.12, 8), Vector3(-15, 0.12, 8), Vector3(-15, 0.12, 10.45), Vector3(-15, 0.12, 5.65), Vector3(-15, 0.12, 8)], "pedestrian", 13, true, true]
	if open.has("delivery_zone"):
		routes["Quai"] = [[Vector3(-12.35, 0.13, 1.45), Vector3(-9.65, 0.13, 1.45), Vector3(-10.2, 0.13, -0.72), Vector3(-9.65, 0.13, 1.45)], "tech", 2, true, true]
	_sync_walkers(world, routes)
	var dock: Node3D = world.room_nodes.get("delivery_zone")
	var vehicle: Node3D = dock.get_node_or_null("DockDeliveryVan") if open.has("delivery_zone") and is_instance_valid(dock) else null
	if is_instance_valid(truck) and truck == vehicle:
		return
	truck = vehicle
	wheels.clear()
	_receipt_time = 0.0
	if truck == null:
		return
	for wheel in truck.get_children():
		if wheel.has_meta("axle"):
			wheels.append(wheel)
	package = dock.get_node("DockTransfer")
	_receipt = Label3D.new()
	_receipt.name = "DeliveryReceipt"
	_receipt.visible = false
	_receipt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_receipt.font_size = 48
	_receipt.pixel_size = 0.012
	_receipt.modulate = Color(0.60, 1.0, 0.81)
	_receipt.outline_size = 9
	_receipt.outline_modulate = Color(0.025, 0.11, 0.15)
	dock.add_child(_receipt)
	_truck_step(world.game, 0.0)

func _free_stop(world, target: Vector2) -> Vector3:
	# En présence d'un module acheté, s'arrêter à côté du meuble.
	if world._nav_point_blocked(target):
		var cell: Vector2i = world._nav_goal_cell(target, false)
		if cell.x >= 0:
			target = world._nav_cell_center(cell)
	return Vector3(target.x, 0.11, target.y)

func _sync_walkers(world, routes: Dictionary) -> void:
	for key in walkers.keys():
		if not routes.has(key):
			walkers[key].actor.queue_free()
			walkers.erase(key)
	for key in routes:
		var spec: Array = routes[key]
		var points: Array = spec[0]
		if walkers.has(key):
			var old: Dictionary = walkers[key]
			if old.points != points:
				old.points = points
				old.index = 0
				old.wait = 0.0
			continue
		var actor := CharacterVisual.new(spec[1], spec[2], spec[3])
		actor.name = "Passage_" + str(key)
		world.add_child(actor)
		actor.position = points[0]
		actor.set_light_tint(world._character_tint)
		walkers[key] = {"actor": actor, "points": points, "index": 1, "wait": 0.0, "outside": spec[4]}

func step(world, delta: float) -> void:
	for key in walkers:
		var path: Dictionary = walkers[key]
		var actor: CharacterVisual = path.actor
		var target: Vector3 = path.points[path.index]
		var moving := false
		if path.wait > 0.0:
			path.wait -= delta
		else:
			if path.outside:
				var direction := target - actor.position
				actor.position = actor.position.move_toward(target, delta * 1.48)
				moving = actor.position != target
				if moving:
					actor.rotation.y = lerp_angle(actor.rotation.y, atan2(-direction.x, -direction.z), minf(delta * 9.0, 1.0))
			else:
				moving = not world._move_character(actor, target, delta, 1.85)
			if not moving:
				path.wait = 1.5 if path.outside else 2.4
				path.index = (int(path.index) + 1) % path.points.size()
		actor.animate_in_view(world.cam, delta, moving, false, false, 1.48 if path.outside else 1.85)
	if is_instance_valid(truck):
		_truck_step(world.game, delta)

func on_delivery_paid(amount: float) -> void:
	if not is_instance_valid(_receipt):
		return
	_receipt_time = 2.0
	_receipt.text = "+%d €" % int(round(amount))
	_receipt.visible = true

func _truck_step(game: TycoonGame, delta: float) -> void:
	# Départ, trajet hors carte, retour, puis déchargement. La distance
	# signée suit deux voies droites reliées par un demi-tour au quai.
	var phase := game.delivery_elapsed / TycoonEconomy.DELIVERY_INTERVAL
	var departing := phase < 0.35
	truck.visible = departing or phase >= 0.55
	if truck.visible:
		var t := phase / 0.35 if departing else clampf((0.9 - phase) / 0.35, 0.0, 1.0)
		var distance := TRIP * t * t * (2.0 - t) * (1.0 if departing else -1.0)
		var angle := clampf(distance / TURN_RADIUS, -PI * 0.5, PI * 0.5)
		var z := TURN_Z + cos(angle) * TURN_RADIUS - maxf(0.0, absf(distance) - BEND)
		truck.position = Vector3(TURN_X + sin(angle) * TURN_RADIUS, 0.115, z)
		truck.rotation.y = PI + angle
		for wheel in wheels:
			wheel.rotation.z = distance / 0.34
	package.visible = phase >= 0.9
	if package.visible:
		var p := smoothstep(0.90, 1.0, phase)
		package.position = Vector3(-5.65, 0.80 + 0.35 * sin(PI * p) - 0.53 * p, 0.12 + 2.66 * p)
	if _receipt_time > 0.0:
		_receipt_time = maxf(0.0, _receipt_time - delta)
		_receipt.position = Vector3(TURN_X, 3.65 - _receipt_time * 0.36, 0)
		_receipt.visible = _receipt_time > 0.0
