extends "res://scripts/rooms/room_module.gd"
## Accueil : lambris et banque d'accueil, plaque lumineuse, file d'attente, salon d'attente.
## L'Accueil étant la pièce de base (coque map_shop à porte unique), aucun tapis ni
## guide d'entrée peint n'est ajouté ici : cela créerait une seconde entrée visuelle.

func build_waiting_area(world, root: Node3D) -> void:
	# Les places 8 et 9 partagent le même canapé. Les ancres gardent leur index
	# quand le nombre de places disponibles évolue.
	var sofa := KenneyAssetLibrary.boxed("furniture", "loungeSofa", 2.18, 0.92, 0.77, 180.0)
	if sofa == null:
		sofa = Node3D.new()
		var cushions := Node3D.new()
		sofa.add_child(cushions)
		cushions.scale.y = 0.58
		world._make_procedural_sofa(cushions, Color(0.20, 0.45, 0.55))
	sofa.name = "WaitingSofa"
	sofa.position = Vector3(-4.0, 0, 3.26)
	sofa.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	root.add_child(sofa)
	var table = world._place_kenney_fit(root, "furniture", "tableCoffeeGlass", 0.95, 0.62, 0.46, 0.0, Vector3(-4.0, 0, 1.95))
	if table == null:
		PropFactory.box(root, Vector3(0.92, 0.42, 0.58), Vector3(-4.0, 0.21, 1.95), Color(0.54, 0.40, 0.27))
	var console := Node3D.new()
	console.name = "ReceptionStorage"
	console.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	root.add_child(console)
	world._make_back_console(console, 3.4, 3.50, 2.8, 0.50, 0.86, Color(0.18, 0.25, 0.29), Color(0.66, 0.50, 0.32), world.COL_ACCENT, "ReceptionConsole", 0.0)
	_build_lounge(world, root)
	world.seat_nodes.clear()
	for chair in GameContent.seat_chairs():
		var node: Node3D
		if bool(chair.get("on_sofa", false)):
			node = Node3D.new()
			node.name = "SofaSeat"
			sofa.add_child(node)
			node.position = chair.pos - sofa.position
		else:
			node = world._make_chair(chair.pos, "south")
			# Les sièges du salon ne font pas partie de la grille de l'Accueil.
			node.remove_from_group(GridManager.GRID_OBSTACLE_GROUP)
			if chair.facing == "north":
				node.rotation.y = PI
			root.add_child(node)
		world.seat_nodes.append(node)

func _build_lounge(world, root: Node3D) -> void:
	# Annexe de l'Accueil. Entrée de plain-pied par le côté ouest du parvis.
	var bounds := GameContent.LOUNGE_BOUNDS
	var lounge := StaticBody3D.new()
	lounge.name = "WaitingLounge"
	lounge.collision_layer = 2
	lounge.collision_mask = 0
	lounge.set_meta("room_id", "reception")
	lounge.position = Vector3(bounds.get_center().x, GameContent.LOUNGE_FLOOR, bounds.get_center().y)
	root.add_child(lounge)
	var pick := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = Vector3(bounds.size.x, 0.2, bounds.size.y)
	pick.shape = volume
	lounge.add_child(pick)
	var trim := Color("99533a")
	var ink := Color(0.09, 0.23, 0.31)
	var ivory := Color(0.86, 0.89, 0.87)
	var wood := Color(0.76, 0.54, 0.31)
	var white := PropFactory.mat(ivory, 0.55, 0.35)
	PropFactory.box(lounge, Vector3(bounds.size.x, 0.10, bounds.size.y), Vector3(0, -0.05, 0), ivory)
	# Lames de chêne en deux teintes et chemin de moquette en terre cuite.
	PropFactory.box(lounge, Vector3(5.96, 0.012, 3.46), Vector3(0, -0.004, 0), Color("926546"))
	for i in 8:
		var oak := Color("cb9662") if i % 3 == 0 else Color("deac76")
		PropFactory.box(lounge, Vector3(5.94, 0.010, 0.405), Vector3(0, 0.003, (i - 3.5) * 0.42), oak)
	PropFactory.box(lounge, Vector3(5.84, 0.012, 1.10), Vector3(-0.09, 0.008, 0), Color("b45737"))
	for side in [-1, 1]:
		var z := float(side) * 1.72
		var height := 1.15 if side > 0 else 0.36
		PropFactory.box(lounge, Vector3(6.10, height, 0.14), Vector3(0, height / 2.0, z), ivory)
		PropFactory.box(lounge, Vector3(6.14, 0.065, 0.19), Vector3(0, height, z), wood)
		PropFactory.box(lounge, Vector3(5.98, 0.024, 0.13), Vector3(0, 0.17, z - side * 0.02), trim)
		PropFactory.box(lounge, Vector3(0.09, 0.018, 0.47), Vector3(-2.51, 0.016, side * 0.15), ivory, Vector3(0, -side * 42, 0))
		var plant: Node3D = world._make_potted_plant(trim, 0.78)
		plant.position = Vector3(-2.65, 0.02, side * 1.34)
		lounge.add_child(plant)
	PropFactory.box(lounge, Vector3(0.15, 0.42, 3.38), Vector3(2.98, 0.21, 0), ivory)
	# Enseigne à horloge derrière les sièges. Aucun toit opaque au-dessus des clients.
	for x in [-1.04, 1.04]:
		PropFactory.box(lounge, Vector3(0.07, 0.66, 0.07), Vector3(x, 1.46, 1.70), ink)
	PropFactory.box(lounge, Vector3(2.53, 0.64, 0.12), Vector3(0, 1.92, 1.70), ink)
	PropFactory.box(lounge, Vector3(2.55, 0.055, 0.15), Vector3(0, 1.61, 1.70), trim)
	PropFactory.cyl(lounge, 0.20, 0.20, 0.035, Vector3(0.84, 1.94, 1.62), ivory, Vector3(90, 0, 0), white, 16)
	PropFactory.box(lounge, Vector3(0.028, 0.14, 0.035), Vector3(0.84, 2.00, 1.59), ink)
	PropFactory.box(lounge, Vector3(0.105, 0.028, 0.035), Vector3(0.80, 1.94, 1.59), ink)
	var label := Label3D.new()
	label.text = "ATTENTE"
	label.font_size = 56
	label.pixel_size = 0.0058
	label.outline_size = 0
	label.position = Vector3(-0.26, 1.94, 1.62)
	label.rotation.y = PI
	lounge.add_child(label)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.94, 0.93, 0.82)
	lamp.position = Vector3(0, 2.4, 0)
	lamp.light_energy = 0.78
	lamp.omni_range = 5.2
	lamp.shadow_enabled = false
	lounge.add_child(lamp)
	for point in GameContent.queue_points():
		PropFactory.cyl(lounge, 0.16, 0.16, 0.015, point - lounge.position + Vector3.UP * 0.016, trim, Vector3.ZERO, null, 12, "QueueMarker")

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var trim: Color = look.get("trim", accent)
	var rec_wood := Color(0.52, 0.43, 0.32)
	# Lambris de part et d'autre de l'ouverture nord (x ≈ 0) vers la Réserve.
	world._add_wall_panel(root, -4.1, 0.98, 4.6, 0.92, rec_wood.darkened(0.12), trim.darkened(0.28), "ReceptionSlatWallWest")
	world._add_wall_panel(root, 3.4, 0.98, 4.2, 0.92, rec_wood.darkened(0.12), trim.darkened(0.28), "ReceptionSlatWall")
	for i in 6:
		world._flat_box(root, Vector3(0.10, 0.90, 0.03), Vector3(1.65 + float(i) * 0.62, 0.98, 3.625), rec_wood.lightened(0.08), null, "ReceptionSlat_%d" % i)
	# Plaque et banque d'accueil décalées à l'est du passage nord.
	world._add_wall_panel(root, 3.4, 1.30, 2.10, 0.42, Color(0.12, 0.18, 0.21), trim.lightened(0.15), "ReceptionSignPlaque", 3.60)
	world._flat_box(root, Vector3(1.30, 0.07, 0.03), Vector3(3.4, 1.34, 3.565), trim, PropFactory.mat(trim, 0.7, 0.4), "ReceptionSignGlow")
	world._make_back_console(root, 3.4, 3.50, 2.8, 0.50, 0.86, Color(0.18, 0.25, 0.29), Color(0.66, 0.50, 0.32), trim, "ReceptionConsole")
	world._make_queue_post(root, Vector3(-2.7, 0.125, -2.85), trim, 0)
	world._make_queue_post(root, Vector3(-0.5, 0.125, -2.85), trim, 1)
	world._make_queue_post(root, Vector3(1.7, 0.125, -2.85), trim, 2)
	PropFactory.box(root, Vector3(2.1, 0.035, 0.035), Vector3(-1.6, 1.02, -2.85), Color(0.18, 0.22, 0.27), Vector3.ZERO, null, "QueueRopeA")
	PropFactory.box(root, Vector3(2.1, 0.035, 0.035), Vector3(0.6, 1.02, -2.85), Color(0.18, 0.22, 0.27), Vector3.ZERO, null, "QueueRopeB")

func build_decor(world, root: Node3D, accent: Color) -> void:
	world._make_room_rug(root, Vector3(2.0, 0, -1.35), 4.6, 2.2, accent.darkened(0.38), accent.lightened(0.30))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-5.95, 0.12, 2.65), Color(0.25, 0.63, 0.35), 0.95, 0)
	world._place_kenney_fit(root, "furniture", "loungeSofa", 1.9, 0.90, 0.90, 180.0, Vector3(-4.0, 0.12, 3.05))
	world._place_kenney_fit(root, "furniture", "tableCoffeeGlass", 0.95, 0.62, 0.46, 0.0, Vector3(-4.0, 0.12, 1.95))

func floor_picto_local() -> Vector2:
	return Vector2(-3.3, 0.9)
