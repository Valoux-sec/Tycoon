extends "res://scripts/rooms/room_module.gd"
## Accueil : lambris et banque d'accueil, plaque lumineuse, file d'attente, salon d'attente.
## L'Accueil étant la pièce de base (coque map_shop à porte unique), aucun tapis ni
## guide d'entrée peint n'est ajouté ici : cela créerait une seconde entrée visuelle.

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
