extends "res://scripts/rooms/room_module.gd"
## Salle de pause : boiseries, kitchenette, étagère à mugs, tableau de menu, horloge,
## distributeur, fontaine à eau et tapis.

const SC := preload("res://scripts/sculpta_asset_library.gd")

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var wall: Color = look.get("wall", Color(0.66, 0.72, 0.76))
	var trim: Color = look.get("trim", accent)
	var brk_wood := Color(0.56, 0.43, 0.30)
	world._flat_box(root, Vector3(12.4, 0.48, 0.05), Vector3(0, 0.39, 3.70), brk_wood.darkened(0.06), null, "BreakWainscot")
	world._flat_box(root, Vector3(12.4, 0.07, 0.08), Vector3(0, 0.67, 3.67), brk_wood.lightened(0.12), null, "BreakWainscotRail")
	world._flat_box(root, Vector3(12.4, 0.06, 0.06), Vector3(0, 0.16, 3.68), wall.darkened(0.22), null, "BreakBaseboard")
	world._make_back_console(root, 2.45, 3.36, 2.9, 0.58, 0.88, Color(0.64, 0.55, 0.44), Color(0.82, 0.74, 0.60), trim, "BreakKitchenette")
	world._flat_box(root, Vector3(2.65, 0.05, 0.24), Vector3(2.45, 1.48, 3.66), brk_wood.lightened(0.08), null, "BreakWallShelf")
	for i in 4:
		PropFactory.cyl(root, 0.065, 0.055, 0.11, Vector3(1.55 + float(i) * 0.55, 1.56, 3.64), Color(0.84, 0.82, 0.76).lerp(trim, 0.25 + float(i) * 0.1), Vector3.ZERO, null, 10, "BreakMug_%d" % i)
	world._add_wall_panel(root, -3.1, 1.08, 2.6, 0.78, Color(0.15, 0.18, 0.20), brk_wood.darkened(0.30), "BreakMenuBoard", 3.66)
	world._flat_box(root, Vector3(1.9, 0.05, 0.03), Vector3(-3.1, 1.30, 3.61), Color(0.82, 0.78, 0.66), null, "BreakChalkLineA")
	world._flat_box(root, Vector3(1.45, 0.045, 0.03), Vector3(-3.3, 1.12, 3.61), Color(0.72, 0.76, 0.68), null, "BreakChalkLineB")
	world._flat_box(root, Vector3(1.70, 0.04, 0.03), Vector3(-3.2, 0.95, 3.61), Color(0.80, 0.68, 0.55), null, "BreakChalkLineC")
	PropFactory.cyl(root, 0.22, 0.22, 0.045, Vector3(-0.45, 1.35, 3.665), Color(0.22, 0.20, 0.18), Vector3(90, 0, 0), null, 18, "BreakClockRim")
	PropFactory.cyl(root, 0.18, 0.18, 0.012, Vector3(-0.45, 1.35, 3.638), Color(0.88, 0.86, 0.80), Vector3(90, 0, 0), null, 18, "BreakClockFace")
	world._flat_box(root, Vector3(0.025, 0.13, 0.02), Vector3(-0.45, 1.40, 3.625), Color(0.14, 0.15, 0.17), null, "BreakClockHandA")
	world._flat_box(root, Vector3(0.09, 0.025, 0.02), Vector3(-0.42, 1.35, 3.625), Color(0.14, 0.15, 0.17), null, "BreakClockHandB")

func build_decor(world, root: Node3D, accent: Color) -> void:
	world._make_room_rug(root, Vector3(-0.6, 0, 0.7), 4.6, 2.4, accent.darkened(0.44), accent.lightened(0.28))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.75), Color(0.27, 0.65, 0.37), 0.86, 2)
	var vend := SC.fitted("vending_machine", 0.94, 0.89, 2.12, 180.0)
	if vend != null:
		vend.position = Vector3(5.85, 0.12, 3.12)
		root.add_child(vend)
	else:
		world._place_kenney_fit(root, "furniture", "kitchenFridgeLarge", 1.0, 0.85, 2.05, 180.0, Vector3(5.85, 0.12, 3.10))
	var cooler := SC.fitted("water_cooler", 0.44, 0.49, 1.54, 180.0)
	if cooler != null:
		cooler.position = Vector3(4.62, 0.12, 3.15)
		root.add_child(cooler)
	else:
		PropFactory.box(root, Vector3(0.44, 1.30, 0.42), Vector3(4.62, 0.77, 3.15), Color(0.72, 0.78, 0.82), Vector3.ZERO, null, "BreakWaterCooler")
		PropFactory.cyl(root, 0.15, 0.15, 0.36, Vector3(4.62, 1.56, 3.15), Color(0.34, 0.62, 0.88), Vector3.ZERO, null, 12, "BreakWaterBottle")
