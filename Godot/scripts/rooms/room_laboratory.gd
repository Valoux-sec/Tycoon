extends "res://scripts/rooms/room_module.gd"
## Laboratoire : panneaux muraux, bandeau lumineux, vitrines à flacons, écran de statut,
## liserés de sol et une lumière d'appoint.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var wall: Color = look.get("wall", Color(0.66, 0.72, 0.76))
	var trim: Color = look.get("trim", accent)
	var floor_col: Color = look.get("floor", Color(0.23, 0.27, 0.33))
	var floor_alt: Color = look.get("floor_alt", floor_col.lightened(0.08))
	var tech_white := Color(0.80, 0.84, 0.86)
	for i in 3:
		world._add_wall_panel(root, -4.0 + float(i) * 4.0, 1.08, 3.65, 0.78, wall.lightened(0.16), wall.darkened(0.28), "LabWallPanel_%d" % i, 3.69)
	world._flat_box(root, Vector3(12.4, 0.06, 0.05), Vector3(0, 1.52, 3.65), trim.darkened(0.05), PropFactory.mat(trim.darkened(0.05), 0.55, 0.4), "LabAccentStrip")
	for i in 8:
		world._flat_box(root, Vector3(0.08, 0.05, 0.04), Vector3(-5.6 + float(i) * 1.6, 1.52, 3.62), trim.lightened(0.22), PropFactory.mat(trim.lightened(0.22), 0.8, 0.35), "LabAccentSegment_%d" % i)
	var lab_glass := PropFactory.mat(Color(0.68, 0.82, 0.88, 0.26), 0.0, 0.10)
	for i in 2:
		var cx := 2.55 + float(i) * 2.2
		world._flat_box(root, Vector3(2.02, 0.42, 0.05), Vector3(cx, 1.20, 3.67), tech_white.darkened(0.20), null, "LabCabinetFrame_%d" % i)
		world._flat_box(root, Vector3(1.84, 0.28, 0.06), Vector3(cx, 1.20, 3.635), Color.WHITE, lab_glass, "LabCabinetGlass_%d" % i)
		world._flat_box(root, Vector3(1.84, 0.035, 0.065), Vector3(cx, 1.075, 3.63), tech_white, null, "LabCabinetShelf_%d" % i)
		for k in 3:
			var bx := cx - 0.62 + float(k) * 0.62
			var bcol := Color(0.48, 0.74, 0.78).lerp(Color(0.82, 0.72, 0.56), float((k + i) % 3) * 0.35)
			PropFactory.cyl(root, 0.05, 0.055, 0.16, Vector3(bx, 1.17, 3.61), bcol, Vector3.ZERO, null, 10, "LabBottle_%d_%d" % [i, k])
	world._add_wall_screen(root, -2.2, 1.22, 1.45, 0.48, Color(0.34, 0.66, 0.78), "LabStatusScreen")
	for sx in [-1.0, 1.0]:
		world._floor_paint(root, 0.09, 6.3, float(sx) * 6.15, 0.0, floor_alt.lightened(0.28), "LabFloorEdgeV")
	for sz in [-1.0, 1.0]:
		world._floor_paint(root, 12.3, 0.09, 0.0, float(sz) * 3.15, floor_alt.lightened(0.28), "LabFloorEdgeH")

func build_decor(world, root: Node3D, accent: Color) -> void:
	world._make_room_rug(root, Vector3(0.0, 0, -2.45), 4.2, 1.3, accent.darkened(0.46), accent.lightened(0.22))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.80), Color(0.24, 0.62, 0.36), 0.90, 0)

func accent_light_positions() -> Array:
	return [Vector3(3.4, 2.0, 2.7)]
