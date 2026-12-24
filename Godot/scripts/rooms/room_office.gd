extends "res://scripts/rooms/room_module.gd"
## Bureau : boiseries, panneau d'affichage, fenêtre, crédence et dossiers.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var wall: Color = look.get("wall", Color(0.66, 0.72, 0.76))
	var trim: Color = look.get("trim", accent)
	var off_wood := Color(0.54, 0.42, 0.30)
	world._flat_box(root, Vector3(12.4, 0.52, 0.05), Vector3(0, 0.40, 3.70), off_wood.darkened(0.08), null, "OfficeWainscot")
	world._flat_box(root, Vector3(12.4, 0.07, 0.08), Vector3(0, 0.70, 3.67), off_wood.lightened(0.10), null, "OfficeWainscotRail")
	world._flat_box(root, Vector3(12.4, 0.06, 0.06), Vector3(0, 0.16, 3.68), wall.darkened(0.22), null, "OfficeBaseboard")
	world._add_wall_panel(root, -3.4, 1.22, 2.5, 0.70, Color(0.58, 0.48, 0.34), off_wood.darkened(0.30), "OfficePinBoard", 3.66)
	var paper_cols := [Color(0.84, 0.82, 0.72), Color(0.72, 0.78, 0.82), Color(0.82, 0.74, 0.64), Color(0.75, 0.80, 0.72), Color(0.80, 0.76, 0.82)]
	for i in 5:
		var px := -4.35 + float(i) * 0.46
		var py := 1.22 + (0.07 if i % 2 == 0 else -0.05)
		world._flat_box(root, Vector3(0.33, 0.40, 0.022), Vector3(px, py, 3.612), paper_cols[i], null, "OfficePaper_%d" % i, Vector3(0, 0, -4.0 + float(i % 3) * 4.0))
	world._add_wall_panel(root, 3.3, 1.12, 2.9, 0.84, Color(0.17, 0.20, 0.23), off_wood.darkened(0.32), "OfficeWindow", 3.66)
	var office_glass := PropFactory.mat(Color(0.56, 0.70, 0.80), 0.22, 0.12)
	for i in 2:
		world._flat_box(root, Vector3(1.30, 0.68, 0.03), Vector3(2.66 + float(i) * 1.30, 1.12, 3.61), Color.WHITE, office_glass, "OfficeWindowPane_%d" % i)
	world._flat_box(root, Vector3(0.05, 0.74, 0.05), Vector3(3.31, 1.12, 3.58), Color(0.16, 0.18, 0.20), null, "OfficeWindowMullion")
	world._flat_box(root, Vector3(2.72, 0.045, 0.05), Vector3(3.3, 1.12, 3.58), Color(0.16, 0.18, 0.20), null, "OfficeWindowBar")
	world._make_back_console(root, 0.8, 3.36, 2.6, 0.50, 0.78, off_wood.darkened(0.18), off_wood.lightened(0.12), trim, "OfficeCredenza")
	for i in 4:
		PropFactory.box(root, Vector3(0.16, 0.26, 0.22), Vector3(0.10 + float(i) * 0.22, 1.03, 3.36), Color(0.24, 0.34, 0.42).lightened(0.04 * float(i)), Vector3.ZERO, null, "OfficeFolder_%d" % i)
	world._floor_paint(root, 5.6, 0.10, 0.0, -3.25, trim.darkened(0.35), "OfficeFloorLineS")

func build_decor(world, root: Node3D, accent: Color) -> void:
	world._make_room_rug(root, Vector3(0.0, 0, -1.55), 4.4, 2.0, accent.darkened(0.46), accent.lightened(0.28))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.80), Color(0.26, 0.64, 0.36), 0.88, 1)
	world._place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.58, 1.86, 180.0, Vector3(6.10, 0.12, 2.95))
