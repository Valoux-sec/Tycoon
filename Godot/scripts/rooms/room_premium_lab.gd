extends "res://scripts/rooms/room_module.gd"
## Salle premium. L’éclairage et la vitrine identifient la pièce, sans second salon.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var trim: Color = look.get("trim", accent)
	var dark := Color(0.15, 0.13, 0.20)
	var champagne := trim.lightened(0.10)
	var metal_mat := PropFactory.mat(champagne, 0.10, 0.32, 0.45)
	var trim_mat := PropFactory.mat(champagne, 0.45, 0.35, 0.35)
	# Deux panneaux laqués encadrent le passage central nord (x ≈ 0).
	var panels := [
		{"x": -3.72, "w": 4.15, "inlays": [-5.55, -2.25]},
		{"x": 3.86, "w": 4.42, "inlays": [2.28, 5.56]},
	]
	for i in panels.size():
		var panel: Dictionary = panels[i]
		var px := float(panel.x)
		var pw := float(panel.w)
		world._add_wall_panel(root, px, 1.04, pw, 1.02, Color(0.17, 0.15, 0.23), trim.darkened(0.28), "PremiumBackPanel_%d" % i, 3.69)
		for k in (panel.inlays as Array).size():
			world._flat_box(root, Vector3(0.04, 0.94, 0.035), Vector3(float(panel.inlays[k]), 1.04, 3.625), champagne, metal_mat, "PremiumInlay_%d_%d" % [i, k])
		world._flat_box(root, Vector3(pw - 0.18, 0.05, 0.035), Vector3(px, 1.53, 3.625), champagne, trim_mat, "PremiumInlayTop_%d" % i)
		world._flat_box(root, Vector3(pw - 0.18, 0.045, 0.04), Vector3(px, 0.535, 3.63), champagne.darkened(0.25), null, "PremiumPanelSkirt_%d" % i)
	# Appliques verticales encadrant discrètement l'ouverture nord.
	for sx in [-1.42, 1.42]:
		world._flat_box(root, Vector3(0.13, 0.46, 0.045), Vector3(float(sx), 1.18, 3.63), Color(0.12, 0.11, 0.16), null, "PremiumSconceBase")
		world._flat_box(root, Vector3(0.055, 0.36, 0.035), Vector3(float(sx), 1.18, 3.60), Color(0.95, 0.80, 0.56), PropFactory.mat(Color(1.0, 0.82, 0.58), 1.25, 0.35), "PremiumSconceGlow")
	world._add_wall_screen(root, -4.80, 0.94, 0.95, 0.82, Color(0.54, 0.42, 0.68), "PremiumWallDisplay")
	world._make_back_console(root, 4.02, 3.30, 4.18, 0.60, 0.94, dark, Color(0.56, 0.50, 0.44), trim, "PremiumBackBench")
	var premium_glass := PropFactory.mat(Color(0.78, 0.86, 0.94, 0.20), 0.0, 0.08)
	world._flat_box(root, Vector3(1.55, 0.62, 0.04), Vector3(4.75, 1.40, 2.99), Color.WHITE, premium_glass, "PremiumShowcaseGlass")
	for sx in [3.98, 5.52]:
		PropFactory.box(root, Vector3(0.04, 0.64, 0.50), Vector3(float(sx), 1.40, 3.28), champagne, Vector3.ZERO, metal_mat, "PremiumShowcasePost")
	world._flat_box(root, Vector3(1.60, 0.045, 0.54), Vector3(4.75, 1.735, 3.28), champagne, metal_mat, "PremiumShowcaseTop")
	world._flat_box(root, Vector3(1.42, 0.035, 0.03), Vector3(4.75, 1.69, 3.02), Color(0.96, 0.86, 0.68), PropFactory.mat(Color(1.0, 0.88, 0.68), 1.15, 0.35), "PremiumShowcaseLight")
	var show_dev := PropFactory.create_device("Tablette", trim)
	show_dev.name = "PremiumShowcaseDevice"
	show_dev.scale = Vector3.ONE * 1.45
	show_dev.position = Vector3(4.75, 1.075, 3.30)
	root.add_child(show_dev)
	# Petits objets de présentation sur le comptoir (boîte écrin, linge plié, plaque).
	PropFactory.box(root, Vector3(0.42, 0.06, 0.30), Vector3(2.32, 1.12, 3.28), Color(0.08, 0.09, 0.12), Vector3(0, 8, 0), null, "PremiumTray")
	PropFactory.box(root, Vector3(0.16, 0.07, 0.07), Vector3(2.20, 1.18, 3.28), Color(0.92, 0.82, 0.62), Vector3(0, 8, 0), null, "PremiumRingBox")
	PropFactory.cyl(root, 0.035, 0.035, 0.025, Vector3(2.20, 1.225, 3.28), champagne, Vector3.ZERO, metal_mat, 12, "PremiumWatchDisplay")
	world._flat_box(root, Vector3(0.60, 0.05, 0.035), Vector3(5.95, 1.14, 3.03), champagne, metal_mat, "PremiumBenchPlaque")
	# Habillage mural latéral : cadres laqués et filets champagne, hors passages.
	_add_side_art(world, root, -1.0, -2.34, accent, champagne)
	_add_side_art(world, root, 1.0, 2.12, accent, champagne)

func build_decor(world, root: Node3D, _accent: Color) -> void:
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.75), Color(0.27, 0.62, 0.38), 0.85, 1)
	world._place_sculta_plant(root, Vector3(6.24, 0.12, 2.58), Color(0.27, 0.62, 0.38), 0.78, 2)

func accent_light_positions() -> Array:
	return [Vector3(3.35, 2.0, 2.65), Vector3(-3.75, 2.05, 2.45), Vector3(4.55, 2.05, -2.35)]

func _add_side_art(world, root: Node3D, side: float, z: float, accent: Color, champagne: Color) -> void:
	var x := side * 6.66
	var metal := PropFactory.mat(champagne, 0.18, 0.32, 0.45)
	world._flat_box(root, Vector3(0.055, 0.78, 1.20), Vector3(x, 1.10, z), champagne.darkened(0.12), metal, "PremiumSideArtFrame")
	world._flat_box(root, Vector3(0.035, 0.64, 1.04), Vector3(x - side * 0.035, 1.10, z), Color(0.12, 0.11, 0.18), PropFactory.mat(Color(0.12, 0.11, 0.18), 0.06, 0.35), "PremiumSideArtCanvas")
	world._flat_box(root, Vector3(0.025, 0.36, 0.55), Vector3(x - side * 0.060, 1.12, z - 0.10), accent.darkened(0.05), PropFactory.mat(accent.darkened(0.05), 0.25, 0.45), "PremiumSideArtShapeA")
	PropFactory.cyl(root, 0.19, 0.19, 0.028, Vector3(x - side * 0.068, 1.12, z + 0.26), champagne, Vector3(0, 0, 90), metal, 18, "PremiumSideArtDisc")
	world._flat_box(root, Vector3(0.04, 0.06, 0.36), Vector3(x - side * 0.055, 0.66, z), champagne.darkened(0.20), metal, "PremiumSideArtCaption")
