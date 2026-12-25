extends "res://scripts/rooms/room_module.gd"
## Salle premium : laque sombre, incrustations champagne, vitrine et écran mural,
## coin salon en velours, chariot d'instruments, colonne vitrée et liserés de sol.
## Les milieux de murs nord/sud (x ≈ 0) et est/ouest (z ≈ 0) restent libres pour
## les ouvertures de passage entre pièces.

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
	# Liserés de sol et filet lounge.
	for sx in [-1.0, 1.0]:
		world._floor_paint(root, 0.10, 6.3, float(sx) * 6.15, 0.0, dark.lightened(0.06), "PremiumFloorEdgeV")
		world._floor_paint(root, 0.05, 5.2, float(sx) * 5.2, -0.4, champagne.darkened(0.25), "PremiumFloorInlay")
	for sz in [-1.0, 1.0]:
		world._floor_paint(root, 12.3, 0.10, 0.0, float(sz) * 3.15, dark.lightened(0.06), "PremiumFloorEdgeH")
	world._floor_paint(root, 3.10, 0.045, 4.62, -1.28, champagne.darkened(0.22), "PremiumLoungeInlay")

func build_decor(world, root: Node3D, accent: Color) -> void:
	var trim: Color = accent
	var champagne := trim.lightened(0.10)
	var metal_mat := PropFactory.mat(champagne, 0.10, 0.32, 0.45)
	world._make_room_rug(root, Vector3(0.0, 0, -2.35), 4.0, 1.5, accent.darkened(0.55), accent.lightened(0.15))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.75), Color(0.27, 0.62, 0.38), 0.85, 1)
	world._place_sculta_plant(root, Vector3(6.24, 0.12, 2.58), Color(0.27, 0.62, 0.38), 0.78, 2)
	# Coin salon en velours au sud-est, sur un tapis dédié, hors passage sud.
	world._make_room_rug(root, Vector3(4.55, 0, -2.42), 2.55, 1.80, accent.darkened(0.58), accent.lightened(0.12))
	var lounge := Node3D.new()
	lounge.name = "PremiumLoungeCorner"
	lounge.position = Vector3(4.55, 0.025, -2.96)
	lounge.rotation_degrees.y = 180.0
	root.add_child(lounge)
	world._make_procedural_sofa(lounge, Color(0.30, 0.21, 0.38))
	PropFactory.box(lounge, Vector3(0.46, 0.34, 0.14), Vector3(-0.48, 0.72, 0.28), Color(0.82, 0.64, 0.34), Vector3(-8, 0, 6), PropFactory.mat(Color(0.82, 0.64, 0.34), 0.05, 0.55), "PremiumSofaCushionA")
	PropFactory.box(lounge, Vector3(0.42, 0.30, 0.13), Vector3(0.50, 0.70, 0.30), Color(0.62, 0.48, 0.68), Vector3(-8, 0, -5), null, "PremiumSofaCushionB")
	_add_lounge_table(world, root, Vector3(4.55, 0.145, -1.92), champagne, metal_mat)
	_add_floor_lamp(world, root, Vector3(5.96, 0.145, -2.55), champagne, metal_mat)
	# Chariot d'instruments au nord-ouest, hors axe du passage nord.
	_add_instrument_cart(world, root, Vector3(-2.72, 0.12, 2.66), 0.0, accent, champagne)
	# Colonne vitrée d'exposition le long du mur est, hors milieu de mur.
	_add_glass_column(world, root, Vector3(6.32, 0.12, -2.20), 90.0, accent, champagne)
	# Petit présentoir mural de montres sur le panneau gauche, au-dessus du meuble.
	PropFactory.box(root, Vector3(0.72, 0.44, 0.10), Vector3(-3.55, 1.12, 3.58), Color(0.10, 0.09, 0.14), Vector3.ZERO, null, "PremiumWatchBoard")
	world._flat_box(root, Vector3(0.64, 0.36, 0.025), Vector3(-3.55, 1.12, 3.52), Color(0.24, 0.18, 0.34), PropFactory.mat(Color(0.24, 0.18, 0.34), 0.08, 0.4), "PremiumWatchBoardInset")
	for i in 3:
		PropFactory.cyl(root, 0.060, 0.060, 0.035, Vector3(-3.77 + float(i) * 0.22, 1.13, 3.49), champagne if i != 1 else Color(0.75, 0.52, 0.86), Vector3(90, 0, 0), metal_mat, 14, "PremiumWatchBoardDial_%d" % i)
		world._flat_box(root, Vector3(0.028, 0.11, 0.03), Vector3(-3.77 + float(i) * 0.22, 1.13, 3.46), Color(0.12, 0.10, 0.16), null, "PremiumWatchBoardStrap_%d" % i)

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

func _add_lounge_table(world, root: Node3D, pos: Vector3, champagne: Color, metal_mat: Material) -> void:
	var holder := Node3D.new()
	holder.name = "PremiumLoungeTable"
	holder.position = pos
	root.add_child(holder)
	var marble := Color(0.86, 0.84, 0.80)
	PropFactory.box(holder, Vector3(0.98, 0.055, 0.58), Vector3(0, 0.43, 0), marble, Vector3.ZERO, null, "LoungeTableTop")
	for sx in [-0.38, 0.38]:
		for sz in [-0.20, 0.20]:
			PropFactory.box(holder, Vector3(0.035, 0.40, 0.035), Vector3(float(sx), 0.21, float(sz)), champagne, Vector3.ZERO, metal_mat, "LoungeTableLeg")
	PropFactory.box(holder, Vector3(0.84, 0.03, 0.44), Vector3(0, 0.19, 0), champagne.darkened(0.15), Vector3.ZERO, metal_mat, "LoungeTableStretcher")
	PropFactory.box(holder, Vector3(0.40, 0.085, 0.28), Vector3(-0.18, 0.50, 0.02), Color(0.16, 0.15, 0.20), Vector3.ZERO, null, "LoungeTableTray")
	PropFactory.cyl(holder, 0.035, 0.045, 0.11, Vector3(-0.27, 0.60, 0.02), champagne, Vector3.ZERO, metal_mat, 12, "LoungeFluteA")
	PropFactory.cyl(holder, 0.035, 0.045, 0.11, Vector3(-0.11, 0.60, 0.02), champagne, Vector3.ZERO, metal_mat, 12, "LoungeFluteB")
	PropFactory.box(holder, Vector3(0.20, 0.022, 0.28), Vector3(0.25, 0.47, 0.0), Color(0.86, 0.88, 0.90), Vector3(0, -8, 0), null, "LoungeTableFolder")
	PropFactory.box(holder, Vector3(0.04, 0.16, 0.04), Vector3(0.30, 0.57, 0.07), Color(0.12, 0.14, 0.18), Vector3.ZERO, null, "LoungeTableOrchidPot")
	PropFactory.sphere(holder, 0.085, Vector3(0.30, 0.68, 0.07), Color(0.62, 0.40, 0.78), Vector3(1.0, 0.85, 1.0), PropFactory.mat(Color(0.68, 0.44, 0.86), 0.12, 0.6), "LoungeTableOrchid")

func _add_floor_lamp(world, root: Node3D, pos: Vector3, champagne: Color, metal_mat: Material) -> void:
	var holder := Node3D.new()
	holder.name = "PremiumFloorLamp"
	holder.position = pos
	root.add_child(holder)
	PropFactory.cyl(holder, 0.20, 0.24, 0.045, Vector3(0, 0.022, 0), Color(0.12, 0.11, 0.16), Vector3.ZERO, null, 16, "FloorLampBase")
	PropFactory.cyl(holder, 0.025, 0.032, 1.38, Vector3(0, 0.72, 0), champagne, Vector3.ZERO, metal_mat, 10, "FloorLampPole")
	PropFactory.cyl(holder, 0.13, 0.22, 0.30, Vector3(0, 1.50, 0), Color(0.95, 0.84, 0.64), Vector3.ZERO, PropFactory.mat(Color(1.0, 0.86, 0.64), 0.95, 0.48), 16, "FloorLampShade")
	PropFactory.cyl(holder, 0.14, 0.14, 0.025, Vector3(0, 1.36, 0), champagne, Vector3.ZERO, metal_mat, 16, "FloorLampCollar")

func _add_instrument_cart(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color, champagne: Color) -> void:
	var holder := Node3D.new()
	holder.name = "PremiumInstrumentCart"
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var metal_mat := PropFactory.mat(champagne, 0.15, 0.32, 0.45)
	var tray := Color(0.17, 0.15, 0.22)
	var w := 1.02
	var d := 0.58
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.box(holder, Vector3(0.045, 0.88, 0.045), Vector3(float(sx) * (w * 0.5 - 0.05), 0.45, float(sz) * (d * 0.5 - 0.05)), champagne, Vector3.ZERO, metal_mat, "InstrumentCartPost")
			PropFactory.cyl(holder, 0.065, 0.065, 0.045, Vector3(float(sx) * (w * 0.5 - 0.08), 0.065, float(sz) * (d * 0.5 - 0.08)), Color(0.11, 0.10, 0.14), Vector3(90, 0, 0), null, 12, "InstrumentCartWheel")
	PropFactory.box(holder, Vector3(w, 0.06, d), Vector3(0, 0.45, 0), Color(0.86, 0.84, 0.80), Vector3.ZERO, null, "InstrumentCartTop")
	PropFactory.box(holder, Vector3(w, 0.05, d), Vector3(0, 0.88, 0), Color(0.86, 0.84, 0.80), Vector3.ZERO, null, "InstrumentCartUpper")
	PropFactory.box(holder, Vector3(w - 0.06, 0.07, d - 0.06), Vector3(0, 0.24, 0), tray, Vector3.ZERO, null, "InstrumentCartLowerTray")
	world._flat_box(holder, Vector3(w + 0.02, 0.035, 0.035), Vector3(0, 0.49, -d * 0.5), champagne, metal_mat, "InstrumentCartTopTrim")
	world._flat_box(holder, Vector3(w + 0.02, 0.03, 0.03), Vector3(0, 0.84, -d * 0.5), champagne, metal_mat, "InstrumentCartMidTrim")
	for sx in [-1.0, 1.0]:
		PropFactory.box(holder, Vector3(0.045, 0.42, 0.045), Vector3(float(sx) * (w * 0.5 + 0.04), 1.10, 0), champagne, Vector3.ZERO, metal_mat, "InstrumentCartPushPost")
	PropFactory.box(holder, Vector3(w + 0.13, 0.045, 0.045), Vector3(0, 1.31, 0), champagne, Vector3.ZERO, metal_mat, "InstrumentCartHandle")
	# Plateau supérieur : tablette de diagnostic, outils et écrin.
	PropFactory.box(holder, Vector3(0.36, 0.025, 0.30), Vector3(-0.22, 0.665, -0.05), tray, Vector3.ZERO, null, "InstrumentCartTrayInset")
	for i in 3:
		PropFactory.box(holder, Vector3(0.035, 0.045, 0.20), Vector3(-0.36 + float(i) * 0.13, 0.715, -0.05), [Color(0.82, 0.84, 0.86), champagne, accent.lightened(0.10)][i], Vector3(0, 0, -6.0 + float(i) * 6.0), null, "InstrumentTool_%d" % i)
	PropFactory.cyl(holder, 0.075, 0.085, 0.035, Vector3(0.27, 0.70, 0.04), champagne, Vector3.ZERO, metal_mat, 16, "InstrumentMagnifierBase")
	PropFactory.cyl(holder, 0.060, 0.060, 0.028, Vector3(0.27, 0.73, 0.04), Color(0.72, 0.88, 0.94, 0.7), Vector3.ZERO, PropFactory.mat(Color(0.78, 0.90, 0.95, 0.7), 0.1, 0.12), 16, "InstrumentMagnifierLens")
	var dev := PropFactory.create_device("Smartphone", accent)
	dev.name = "InstrumentCartDevice"
	dev.scale = Vector3.ONE * 0.78
	dev.position = Vector3(0.0, 0.94, 0.02)
	holder.add_child(dev)
	PropFactory.box(holder, Vector3(0.30, 0.04, 0.24), Vector3(0.0, 0.925, 0.02), Color(0.12, 0.11, 0.16), Vector3.ZERO, null, "InstrumentCartPad")
	PropFactory.box(holder, Vector3(0.34, 0.20, 0.24), Vector3(-0.26, 0.35, 0.0), Color(0.20, 0.18, 0.26), Vector3.ZERO, null, "InstrumentCartCase")
	world._flat_box(holder, Vector3(0.26, 0.035, 0.025), Vector3(-0.26, 0.38, -0.125), champagne, metal_mat, "InstrumentCartCaseLabel")

func _add_glass_column(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color, champagne: Color) -> void:
	var holder := Node3D.new()
	holder.name = "PremiumGlassDisplay"
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var metal_mat := PropFactory.mat(champagne, 0.15, 0.32, 0.45)
	var dark_lacquer := Color(0.13, 0.11, 0.19)
	var glass := PropFactory.mat(Color(0.76, 0.86, 0.94, 0.20), 0.0, 0.08)
	var w := 0.96
	var d := 0.48
	PropFactory.box(holder, Vector3(w, 0.66, d), Vector3(0, 0.33, 0), dark_lacquer, Vector3.ZERO, null, "GlassColumnBase")
	PropFactory.box(holder, Vector3(w + 0.06, 0.055, d + 0.06), Vector3(0, 0.685, 0), champagne, Vector3.ZERO, metal_mat, "GlassColumnShelf")
	PropFactory.box(holder, Vector3(w + 0.06, 0.055, d + 0.06), Vector3(0, 0.025, 0), champagne, Vector3.ZERO, metal_mat, "GlassColumnPlinth")
	world._flat_box(holder, Vector3(w - 0.16, 0.035, 0.025), Vector3(0, 0.42, -d * 0.5 - 0.006), champagne, metal_mat, "GlassColumnBand")
	world._flat_box(holder, Vector3(0.36, 0.06, 0.025), Vector3(0, 0.22, -d * 0.5 - 0.006), Color(0.88, 0.86, 0.82), null, "GlassColumnPlaque")
	PropFactory.box(holder, Vector3(w - 0.08, 0.66, d - 0.06), Vector3(0, 1.03, 0), Color.WHITE, Vector3.ZERO, glass, "GlassColumnCase")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.box(holder, Vector3(0.04, 0.68, 0.04), Vector3(float(sx) * (w * 0.5 - 0.045), 1.03, float(sz) * (d * 0.5 - 0.035)), champagne, Vector3.ZERO, metal_mat, "GlassColumnFrame")
	PropFactory.box(holder, Vector3(w, 0.05, d), Vector3(0, 1.37, 0), dark_lacquer, Vector3.ZERO, null, "GlassColumnTop")
	world._flat_box(holder, Vector3(w - 0.16, 0.035, 0.035), Vector3(0, 1.395, 0.0), Color(0.96, 0.86, 0.66), PropFactory.mat(Color(1.0, 0.88, 0.68), 1.15, 0.35), "GlassColumnTopLight")
	PropFactory.box(holder, Vector3(0.42, 0.05, 0.34), Vector3(0, 0.735, 0), Color(0.36, 0.24, 0.44), Vector3.ZERO, null, "GlassColumnCushion")
	var dev := PropFactory.create_device("Smartwatch", accent)
	dev.name = "GlassColumnDevice"
	dev.scale = Vector3.ONE * 1.05
	dev.position = Vector3(0, 0.90, 0)
	holder.add_child(dev)
