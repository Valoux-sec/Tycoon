extends "res://scripts/rooms/room_module.gd"
## Salle d'exposition : fond de scène, niches lumineuses avec appareils vedettes,
## podium, tapis rouge et deux lumières d'appoint.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var trim: Color = look.get("trim", accent)
	world._add_wall_panel(root, 0.0, 0.93, 12.4, 1.12, Color(0.20, 0.18, 0.16), trim.darkened(0.18), "ShowroomBackdrop")
	var cats := ["Smartphone", "Console", "TV"]
	for i in 3:
		var nx := -4.1 + float(i) * 4.1
		world._add_wall_panel(root, nx, 0.90, 2.85, 0.84, Color(0.10, 0.11, 0.14), trim, "ShowroomNiche_%d" % i, 3.63)
		world._flat_box(root, Vector3(2.60, 0.055, 0.20), Vector3(nx, 0.385, 3.49), Color(0.36, 0.31, 0.22), null, "ShowroomNicheShelf_%d" % i)
		world._flat_box(root, Vector3(2.35, 0.035, 0.035), Vector3(nx, 1.34, 3.57), trim.lightened(0.15), PropFactory.mat(trim.lightened(0.15), 0.85, 0.35), "ShowroomNicheLight_%d" % i)
		var dev := PropFactory.create_device(str(cats[i]), trim)
		dev.name = "ShowroomExhibit_%d" % i
		dev.scale = Vector3.ONE * (1.65 if i == 0 else (1.35 if i == 1 else 1.25))
		dev.position = Vector3(nx, 0.415, 3.47)
		root.add_child(dev)
	world._floor_paint(root, 2.2, 5.0, 0.0, -1.25, Color(0.48, 0.42, 0.30), "ShowroomRunway")
	for sx in [-1.0, 1.0]:
		world._floor_paint(root, 0.08, 5.0, float(sx) * 1.14, -1.25, trim.darkened(0.05), "ShowroomRunwayEdge")
	world._floor_paint(root, 0.72, 0.72, -5.30, 0.60, trim.darkened(0.35), "ShowroomPlinthBase")
	PropFactory.box(root, Vector3(0.62, 0.82, 0.62), Vector3(-5.30, 0.53, 0.60), Color(0.82, 0.80, 0.74), Vector3.ZERO, null, "ShowroomPlinth")
	var plinth_dev := PropFactory.create_device("Smartwatch", trim)
	plinth_dev.name = "ShowroomPlinthExhibit"
	plinth_dev.scale = Vector3.ONE * 1.7
	plinth_dev.position = Vector3(-5.30, 0.95, 0.60)
	root.add_child(plinth_dev)

func build_decor(world, root: Node3D, accent: Color) -> void:
	world._make_room_rug(root, Vector3(-2.9, 0, -2.6), 2.6, 1.3, accent.darkened(0.50), accent.lightened(0.20))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.75), Color(0.25, 0.66, 0.38), 0.92, 0)
	world._place_sculta_plant(root, Vector3(6.0, 0.12, 2.75), Color(0.25, 0.66, 0.38), 0.82, 1)

func accent_light_positions() -> Array:
	return [Vector3(-3.9, 2.15, 2.1), Vector3(3.9, 2.15, 2.1)]
