extends "res://scripts/world_navigation.gd"
## Établis, personnages (employés et clients) et appareils des établis.

var _seen_customers: Dictionary = {}

func _sync_benches() -> void:
	if game == null:
		return
	for bench_id in game.bench_levels.keys():
		var bench_key := str(bench_id)
		var slot := game.slot_def(bench_key)
		if not bench_visuals.has(bench_id) or not is_instance_valid(bench_visuals[bench_id]):
			var node := BenchVisual.new(str(slot.get("label", bench_key)))
			benches_root.add_child(node)
			bench_visuals[bench_id] = node
		var bv: BenchVisual = bench_visuals[bench_id]
		var bench_pos := _slot_world_pos(bench_key)
		var floor_y := _slot_floor_y(bench_key)
		bv.position = Vector3(bench_pos.x, floor_y, bench_pos.y)
		var tier := game.bench_tier(bench_key)
		bv.set_tier(game.bench_tier_index(bench_key), str(tier.name), tier.color)
		_apply_flat_shadow_policy(bv)

var _worker_indices := {}

func _sync_workers() -> void:
	if game == null:
		return
	var desired: Dictionary = {}
	var counts := {"tech": 0, "cashier": 0}
	_worker_indices.clear()
	for emp in game.employees:
		desired[str(emp.id)] = emp
		var role := "cashier" if emp.role_type == "cashier" else "tech"
		_worker_indices[str(emp.id)] = counts[role]
		counts[role] += 1
	if game.bench_staff.values().has(GameContent.FREE_AGENT):
		desired[GameContent.FREE_AGENT] = game._free_agent_employee()
	for id in workers.keys():
		if not desired.has(id) or not is_instance_valid(workers[id]):
			if is_instance_valid(workers[id]):
				workers[id].queue_free()
			workers.erase(id)
	for id in desired.keys():
		if workers.has(id):
			continue
		var emp: Dictionary = desired[id]
		var node: CharacterVisual
		var emp_hash := absi(str(id).hash())
		if str(emp.role_type) == "cashier":
			node = CharacterVisual.new("cashier", 71 + emp_hash % 11, emp_hash % 2 == 0)
		elif id == GameContent.FREE_AGENT:
			node = CharacterVisual.new("manager", 3, false)
		else:
			node = CharacterVisual.new("tech", emp_hash % 997, emp_hash % 3 == 0)
		characters_root.add_child(node)
		node.set_light_tint(_character_tint)
		_ensure_character_fill(node)
		var info := _worker_target(id)
		node.global_position = info.target
		node.rotation.y = PI if (not bool(info.is_cashier) and not bool(info.busy) and str(info.bench_id) != "") else 0.0
		workers[id] = node

func _worker_target(id: String) -> Dictionary:
	var emp := game.employee_by_id(id)
	if emp.is_empty():
		return {"target": GameContent.WORKER_IDLE_POINT, "bench_id": "", "busy": false, "is_cashier": false}
	var tidx := int(_worker_indices.get(id, 0))
	if str(emp.role_type) == "cashier":
		return {"target": GameContent.cashier_stand_point(tidx), "bench_id": "", "busy": game.is_employee_busy(id), "is_cashier": true}
	var busy := game.is_employee_busy(id)
	var bench_id := game._assigned_bench_of(id)
	if busy:
		return {"target": GameContent.tech_counter_point(tidx), "bench_id": bench_id, "busy": true, "is_cashier": false}
	if bench_id != "":
		var work_point := GameContent.bench_work_point(_slot_world_pos(bench_id))
		work_point.y = _slot_floor_y(bench_id)
		return {"target": work_point, "bench_id": bench_id, "busy": false, "is_cashier": false}
	return {"target": GameContent.WORKER_IDLE_POINT + Vector3(tidx * 0.7, 0.0, 0.0), "bench_id": "", "busy": false, "is_cashier": false}

func _sync_all_customers(inside: bool) -> void:
	for id in customer_vis.keys():
		var e = customer_vis[id]
		if e != null and is_instance_valid(e.node):
			e.node.queue_free()
	customer_vis.clear()
	for entry in leaving_customers:
		if is_instance_valid(entry.node):
			entry.node.queue_free()
	leaving_customers.clear()
	for cust in game.customers:
		_ensure_customer_visual(cust, inside)

func _ensure_customer_visual(cust: Dictionary, inside: bool) -> Dictionary:
	if customer_vis.has(cust.id):
		return customer_vis[cust.id]
	var seed_v := absi(str(cust.id).hash()) + (17 if bool(cust.get("female", false)) else 0)
	var node := CharacterVisual.new("customer", seed_v, bool(cust.get("female", false)))
	customers_root.add_child(node)
	node.set_light_tint(_character_tint)
	_ensure_character_fill(node)
	if inside:
		var info := game.customer_target_info(cust)
		node.global_position = info.point
		var seat_idx := int(cust.get("place", {}).get("index", 0))
		node.rotation.y = customer_facing_yaw(bool(info.seated), seat_idx)
	else:
		node.global_position = Vector3(GameContent.SPAWN_OUTSIDE.x + rng.randf_range(-1.7, 1.7), 0.0, GameContent.SPAWN_OUTSIDE.z)
		# Arrivée depuis le sud : regard tourné vers le hall et la boutique (+Z).
		node.rotation.y = PI
	var entry := {"node": node, "entered": inside}
	if not inside:
		# Client encore dehors : il rejoint le hall sans être bousculé par les autres arrivants.
		node.set_meta("entering", true)
	customer_vis[cust.id] = entry
	return entry

func _update_seats_visibility() -> void:
	if game == null:
		return
	var active: int = game.active_seats()
	for i in seat_nodes.size():
		if is_instance_valid(seat_nodes[i]):
			seat_nodes[i].visible = i < active

func _on_customer_added(cust: Dictionary) -> void:
	_ensure_customer_visual(cust, false)

func _on_customer_removed(cust: Dictionary, _reason: String) -> void:
	if not customer_vis.has(cust.id):
		return
	var entry: Dictionary = customer_vis[cust.id]
	customer_vis.erase(cust.id)
	if game != null:
		game.set_customer_at_counter(str(cust.get("id", "")), false)
	var node: CharacterVisual = entry.node
	if not is_instance_valid(node):
		return
	node.set_donut(0.0, Color.WHITE, false)
	node.remove_meta("entering")
	node.set_meta("leaving", true)
	# La perte de réputation du client est déjà annoncée par le toast HUD de TycoonGame.
	leaving_customers.append({"node": node, "stage": 0, "timer": 0.0, "exit_x": rng.randf_range(-6.0, -1.0)})

func _process_workers(delta: float) -> void:
	for id in workers.keys():
		if not workers.has(id):
			continue
		var node = workers[id]
		if not is_instance_valid(node):
			workers.erase(id)
			continue
		var info := _worker_target(id)
		var arrived := _move_character(node, info.target, delta, 4.0)
		var is_cashier: bool = info.is_cashier
		var busy: bool = info.busy
		var bench_id := str(info.bench_id)
		if arrived:
			# Face au comptoir (clients au sud) ou face à l'établi (au nord).
			var face_yaw := PI if (bench_id != "" and not is_cashier and not busy) else 0.0
			node.rotation.y = lerp_angle(node.rotation.y, face_yaw, clampf(delta * 10.0, 0.0, 1.0))
		game.set_worker_at_counter(id, arrived and (is_cashier or busy))
		if bench_id != "":
			game.set_bench_present(bench_id, arrived and not is_cashier and not busy)
		var task := game.get_worker_progress(id)
		var working := false
		var donut := false
		var prog := 0.0
		var col := COL_GREEN
		if str(task.type) != "":
			if str(task.type) == "intake":
				col = COL_CYAN
			elif str(task.type) == "checkout":
				col = COL_GOLD
			if arrived:
				working = true
				donut = true
				prog = float(task.progress)
		node.animate_in_view(cam, delta, not arrived, working, false, 4.0)
		node.set_donut(prog, col, donut)

func customer_facing_yaw(seated: bool, seat_idx: int) -> float:
	# Modèle tourné vers -Z local : PI = face au comptoir et à la pièce (+Z),
	# -PI/2 = sièges du rang ouest face à l'est, 0 = rangée nord face au sud.
	if not seated:
		return PI
	return PI if _seat_faces_north(seat_idx) else 0.0

func _seat_faces_north(seat_idx: int) -> bool:
	var seats := game._seat_targets if game != null else GameContent.seat_points()
	return seat_idx >= 0 and seat_idx < seats.size() and seats[seat_idx].facing == "north"

func _process_customers(delta: float) -> void:
	_seen_customers.clear()
	var seen := _seen_customers
	for cust in game.customers:
		seen[cust.id] = true
		var entry = customer_vis.get(cust.id)
		if entry == null:
			entry = _ensure_customer_visual(cust, false)
		var node: CharacterVisual = entry.node
		if not is_instance_valid(node):
			customer_vis.erase(cust.id)
			continue
		var tinfo: Dictionary = game.customer_target_info(cust)
		if not bool(entry.entered):
			# Les clients attendus à l'extérieur vont directement à leur place.
			var approach: Vector3 = tinfo.point if tinfo.point.z < GameContent.DOOR_WALL_Z else GameContent.LOBBY_POINT
			var at_lobby := _move_character(node, approach, delta, 3.55)
			node.animate_in_view(cam, delta, true, false, false, 3.55)
			node.set_donut(0.0, Color.WHITE, false)
			game.set_customer_at_counter(str(cust.id), false)
			if at_lobby:
				entry.entered = true
				node.remove_meta("entering")
			continue
		var arrived := _customer_walk(node, tinfo.point, delta, 3.55)
		var seated := arrived and bool(tinfo.seated)
		game.set_customer_at_counter(str(cust.id), arrived and bool(tinfo.get("counter", false)))
		if arrived:
			var seat_idx := int(cust.get("place", {}).get("index", 0))
			var face_yaw := customer_facing_yaw(seated, seat_idx)
			if not seated and not tinfo.counter:
				face_yaw = -PI * 0.5
			node.rotation.y = lerp_angle(node.rotation.y, face_yaw, clampf(delta * 9.0, 0.0, 1.0))
		node.animate_in_view(cam, delta, not arrived, false, seated, 3.55)
		node.set_donut(0.0, Color.WHITE, false)
	# Client retiré sans signal (sécurité)
	for id in customer_vis.keys():
		if not seen.has(id):
			_on_customer_removed({"id": id}, "left")

func _process_leaving(delta: float) -> void:
	for i in range(leaving_customers.size() - 1, -1, -1):
		var entry: Dictionary = leaving_customers[i]
		var node: CharacterVisual = entry.node
		if not is_instance_valid(node):
			leaving_customers.remove_at(i)
			continue
		entry.timer = float(entry.timer) + delta
		if float(entry.timer) > 11.0:
			node.queue_free()
			leaving_customers.remove_at(i)
			continue
		if int(entry.stage) == 0:
			var at_lobby := _customer_walk(node, GameContent.LOBBY_POINT, delta, 3.75)
			node.animate_in_view(cam, delta, true, false, false, 3.75)
			if at_lobby:
				entry.stage = 1
		else:
			var exit_target := Vector3(float(entry.exit_x), 0.0, GameContent.EXIT_OUTSIDE.z)
			var at_exit := _move_character(node, exit_target, delta, 3.95)
			node.animate_in_view(cam, delta, not at_exit, false, false, 3.95)
			if at_exit:
				node.queue_free()
				leaving_customers.remove_at(i)

func _process_benches() -> void:
	for bench_id in bench_visuals.keys():
		var bv = bench_visuals[bench_id]
		if not is_instance_valid(bv):
			continue
		var job = game.bench_jobs.get(bench_id)
		var cjob = game.bench_completed.get(bench_id)
		var dev_id := ""
		if job != null:
			dev_id = str(job.device_id)
		elif cjob != null:
			dev_id = str(cjob.device_id)
		if dev_id == "":
			bv.set_device("", "", Color.WHITE)
			bv.remove_meta("shadow_device")
			bv.set_state(false, false)
		else:
			var data := game.device_by_id(dev_id)
			var cat := str(data.get("category", "Smartphone"))
			var cat_col: Color = game.c.category_colors.get(cat, Color(0.4, 0.7, 0.9))
			bv.set_device(dev_id, cat, cat_col)
			if str(bv.get_meta("shadow_device", "")) != dev_id:
				bv.set_meta("shadow_device", dev_id)
				_apply_flat_shadow_policy(bv)
			var present := bool(game.bench_present.get(bench_id, not game.world_attached))
			bv.set_state(job != null and present, cjob != null)
