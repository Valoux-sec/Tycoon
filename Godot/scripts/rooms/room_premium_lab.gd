extends "res://scripts/rooms/room_module.gd"
## Salle premium : panneau laqué, incrustations champagne, vitrine et écran mural,
## liserés de sol et une lumière d'appoint.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var trim: Color = look.get("trim", accent)
	var dark := Color(0.15, 0.13, 0.20)
	var champagne := trim.lightened(0.10)
	var metal_mat := PropFactory.mat(champagne, 0.10, 0.32, 0.45)
	world._add_wall_panel(root, 1.0, 1.04, 8.8, 1.02, Color(0.17, 0.15, 0.23), trim.darkened(0.28), "PremiumBackPanel", 3.69)
	for i in 4:
		world._flat_box(root, Vector3(0.04, 0.96, 0.035), Vector3(-2.6 + float(i) * 2.4, 1.04, 3.625), champagne, metal_mat, "PremiumInlay_%d" % i)
	world._flat_box(root, Vector3(8.5, 0.05, 0.035), Vector3(1.0, 1.53, 3.625), champagne, PropFactory.mat(champagne, 0.45, 0.35, 0.35), "PremiumInlayTop")
	world._add_wall_screen(root, -4.8, 0.92, 0.95, 0.85, Color(0.54, 0.42, 0.68), "PremiumWallDisplay")
	world._make_back_console(root, 4.0, 3.30, 4.2, 0.60, 0.94, dark, Color(0.56, 0.50, 0.44), trim, "PremiumBackBench")
	var premium_glass := PropFactory.mat(Color(0.78, 0.86, 0.94, 0.20), 0.0, 0.08)
	world._flat_box(root, Vector3(1.55, 0.62, 0.04), Vector3(4.75, 1.40, 2.99), Color.WHITE, premium_glass, "PremiumShowcaseGlass")
	for sx in [3.98, 5.52]:
		PropFactory.box(root, Vector3(0.04, 0.64, 0.50), Vector3(float(sx), 1.40, 3.28), champagne, Vector3.ZERO, metal_mat, "PremiumShowcasePost")
	world._flat_box(root, Vector3(1.60, 0.045, 0.54), Vector3(4.75, 1.735, 3.28), champagne, metal_mat, "PremiumShowcaseTop")
	var show_dev := PropFactory.create_device("Tablette", trim)
	show_dev.name = "PremiumShowcaseDevice"
	show_dev.scale = Vector3.ONE * 1.45
	show_dev.position = Vector3(4.75, 1.075, 3.30)
	root.add_child(show_dev)
	for sx in [-1.0, 1.0]:
		world._floor_paint(root, 0.10, 6.3, float(sx) * 6.15, 0.0, dark.lightened(0.06), "PremiumFloorEdgeV")
		world._floor_paint(root, 0.05, 5.2, float(sx) * 5.2, -0.4, champagne.darkened(0.25), "PremiumFloorInlay")
	for sz in [-1.0, 1.0]:
		world._floor_paint(root, 12.3, 0.10, 0.0, float(sz) * 3.15, dark.lightened(0.06), "PremiumFloorEdgeH")

func build_decor(world, root: Node3D, accent: Color) -> void:
	world._make_room_rug(root, Vector3(0.0, 0, -2.35), 4.0, 1.5, accent.darkened(0.55), accent.lightened(0.15))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.75), Color(0.27, 0.62, 0.38), 0.85, 1)

func accent_light_positions() -> Array:
	return [Vector3(3.4, 2.0, 2.7)]
