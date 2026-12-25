extends "res://scripts/rooms/room_module.gd"
## Salle de pause. Le joueur ajoute le canapé, la table et la machine à café.

const SC := preload("res://scripts/sculpta_asset_library.gd")

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var wall: Color = look.get("wall", Color(0.66, 0.72, 0.76))
	var trim: Color = look.get("trim", accent)
	var brk_wood := Color(0.56, 0.43, 0.30)
	world._flat_box(root, Vector3(12.4, 0.48, 0.05), Vector3(0, 0.39, 3.70), brk_wood.darkened(0.06), null, "BreakWainscot")
	world._flat_box(root, Vector3(12.4, 0.07, 0.08), Vector3(0, 0.67, 3.67), brk_wood.lightened(0.12), null, "BreakWainscotRail")
	world._flat_box(root, Vector3(12.4, 0.06, 0.06), Vector3(0, 0.16, 3.68), wall.darkened(0.22), null, "BreakBaseboard")
	# Kitchenette recentrée à l'est pour laisser le milieu du mur nord libre (ouverture).
	world._make_back_console(root, 2.65, 3.36, 2.70, 0.58, 0.88, Color(0.64, 0.55, 0.44), Color(0.82, 0.74, 0.60), trim, "BreakKitchenette")
	# Placards hauts, crédence carrelée et étagère à mugs.
	world._flat_box(root, Vector3(2.45, 0.52, 0.34), Vector3(2.65, 1.58, 3.62), Color(0.78, 0.70, 0.58), null, "BreakUpperCabinet")
	for i in 3:
		var dx := 1.83 + float(i) * 0.82
		world._flat_box(root, Vector3(0.72, 0.44, 0.025), Vector3(dx, 1.58, 3.435), Color(0.86, 0.79, 0.66), null, "BreakUpperDoor_%d" % i)
		PropFactory.box(root, Vector3(0.035, 0.16, 0.035), Vector3(dx + 0.25, 1.57, 3.41), Color(0.30, 0.26, 0.22), Vector3.ZERO, null, "BreakUpperHandle_%d" % i)
	world._flat_box(root, Vector3(2.50, 0.50, 0.035), Vector3(2.65, 1.14, 3.67), Color(0.82, 0.86, 0.85), PropFactory.mat(Color(0.82, 0.86, 0.85), 0.05, 0.35), "BreakBacksplash")
	for i in 5:
		world._flat_box(root, Vector3(0.022, 0.46, 0.04), Vector3(1.55 + float(i) * 0.55, 1.14, 3.645), Color(0.64, 0.68, 0.68), null, "BreakBacksplashJoint_%d" % i)
	world._flat_box(root, Vector3(2.55, 0.05, 0.24), Vector3(2.65, 1.02, 3.66), brk_wood.lightened(0.08), null, "BreakWallShelf")
	for i in 4:
		PropFactory.cyl(root, 0.065, 0.055, 0.11, Vector3(1.82 + float(i) * 0.54, 1.10, 3.64), Color(0.84, 0.82, 0.76).lerp(trim, 0.25 + float(i) * 0.1), Vector3.ZERO, null, 10, "BreakMug_%d" % i)
	# Évier, robinet, planche et accessoires sur le plan de travail.
	world._flat_box(root, Vector3(0.54, 0.035, 0.34), Vector3(3.30, 1.045, 3.34), Color(0.62, 0.66, 0.68), PropFactory.mat(Color(0.62, 0.66, 0.68), 0.55, 0.25), "BreakSink")
	world._flat_box(root, Vector3(0.44, 0.025, 0.25), Vector3(3.30, 1.052, 3.34), Color(0.26, 0.30, 0.33), PropFactory.mat(Color(0.26, 0.30, 0.33), 0.35, 0.2), "BreakSinkBasin")
	PropFactory.cyl(root, 0.022, 0.026, 0.26, Vector3(3.30, 1.20, 3.54), Color(0.66, 0.68, 0.70), Vector3.ZERO, null, 10, "BreakFaucetStem")
	PropFactory.cyl(root, 0.018, 0.018, 0.22, Vector3(3.30, 1.32, 3.44), Color(0.66, 0.68, 0.70), Vector3(90, 0, 0), null, 10, "BreakFaucetSpout")
	PropFactory.box(root, Vector3(0.42, 0.045, 0.30), Vector3(1.60, 1.055, 3.33), Color(0.68, 0.50, 0.32), Vector3(0, 4, 0), null, "BreakCuttingBoard")
	PropFactory.box(root, Vector3(0.48, 0.30, 0.32), Vector3(2.10, 1.185, 3.38), Color(0.22, 0.24, 0.26), Vector3.ZERO, null, "BreakMicrowave")
	PropFactory.box(root, Vector3(0.32, 0.21, 0.025), Vector3(2.04, 1.18, 3.21), Color(0.10, 0.13, 0.15), Vector3.ZERO, PropFactory.mat(Color(0.10, 0.13, 0.15), 0.25, 0.2), "BreakMicrowaveWindow")
	PropFactory.box(root, Vector3(0.035, 0.22, 0.03), Vector3(2.30, 1.18, 3.21), Color(0.74, 0.76, 0.76), Vector3.ZERO, null, "BreakMicrowaveHandle")
	PropFactory.box(root, Vector3(0.18, 0.07, 0.03), Vector3(2.20, 1.27, 3.205), Color(0.10, 0.12, 0.14), Vector3.ZERO, PropFactory.mat(Color(0.30, 0.78, 0.62), 0.6, 0.3), "BreakMicrowaveDisplay")
	_add_kettle(root, Vector3(2.72, 1.045, 3.36), Color(0.72, 0.74, 0.76), Color(0.16, 0.17, 0.20))
	_add_bowl(root, Vector3(3.78, 1.06, 3.34), Color(0.80, 0.58, 0.34), Color(0.92, 0.74, 0.30), 0.24)
	PropFactory.box(root, Vector3(0.30, 0.28, 0.24), Vector3(3.80, 1.19, 3.58), Color(0.42, 0.40, 0.36), Vector3.ZERO, null, "BreakCoffeeGrinder")
	PropFactory.cyl(root, 0.07, 0.09, 0.12, Vector3(3.80, 1.39, 3.58), Color(0.24, 0.20, 0.18), Vector3.ZERO, null, 12, "BreakCoffeeGrinderHopper")
	# Panneau de menu et horloge déplacés hors du passage nord.
	world._add_wall_panel(root, -3.5, 1.10, 2.6, 0.78, Color(0.15, 0.18, 0.20), brk_wood.darkened(0.30), "BreakMenuBoard", 3.66)
	world._flat_box(root, Vector3(1.9, 0.05, 0.03), Vector3(-3.5, 1.32, 3.61), Color(0.82, 0.78, 0.66), null, "BreakChalkLineA")
	world._flat_box(root, Vector3(1.45, 0.045, 0.03), Vector3(-3.7, 1.14, 3.61), Color(0.72, 0.76, 0.68), null, "BreakChalkLineB")
	world._flat_box(root, Vector3(1.70, 0.04, 0.03), Vector3(-3.6, 0.97, 3.61), Color(0.80, 0.68, 0.55), null, "BreakChalkLineC")
	PropFactory.box(root, Vector3(2.76, 0.065, 0.14), Vector3(-3.5, 0.68, 3.58), brk_wood.darkened(0.12), Vector3.ZERO, null, "BreakMenuTray")
	PropFactory.cyl(root, 0.22, 0.22, 0.045, Vector3(-5.35, 1.42, 3.665), Color(0.22, 0.20, 0.18), Vector3(90, 0, 0), null, 18, "BreakClockRim")
	PropFactory.cyl(root, 0.18, 0.18, 0.012, Vector3(-5.35, 1.42, 3.638), Color(0.88, 0.86, 0.80), Vector3(90, 0, 0), null, 18, "BreakClockFace")
	world._flat_box(root, Vector3(0.025, 0.13, 0.02), Vector3(-5.35, 1.47, 3.625), Color(0.14, 0.15, 0.17), null, "BreakClockHandA")
	world._flat_box(root, Vector3(0.09, 0.025, 0.02), Vector3(-5.32, 1.42, 3.625), Color(0.14, 0.15, 0.17), null, "BreakClockHandB")

func build_decor(world, root: Node3D, _accent: Color) -> void:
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

func accent_light_positions() -> Array:
	return [Vector3(-4.7, 2.05, -1.9), Vector3(2.65, 2.05, 2.15), Vector3(4.95, 2.05, -1.55)]

func _add_kettle(root: Node3D, pos: Vector3, metal: Color, handle: Color) -> void:
	PropFactory.cyl(root, 0.085, 0.11, 0.19, pos + Vector3(0, 0.095, 0), metal, Vector3.ZERO, null, 14, "BreakKettleBody")
	PropFactory.cyl(root, 0.06, 0.07, 0.045, pos + Vector3(0, 0.21, 0), metal.darkened(0.10), Vector3.ZERO, null, 12, "BreakKettleLid")
	PropFactory.sphere(root, 0.035, pos + Vector3(0, 0.25, 0), handle, Vector3.ONE, null, "BreakKettleKnob", 8, 5)
	PropFactory.cyl(root, 0.028, 0.022, 0.13, pos + Vector3(0.12, 0.16, 0), metal, Vector3(0, 0, -48), null, 8, "BreakKettleSpout")
	PropFactory.box(root, Vector3(0.035, 0.19, 0.13), pos + Vector3(-0.11, 0.14, 0), handle, Vector3(0, 0, 12), null, "BreakKettleHandle")

func _add_bowl(root: Node3D, pos: Vector3, bowl: Color, fruit: Color, radius: float) -> void:
	PropFactory.cyl(root, radius * 0.72, radius * 0.46, 0.10, pos + Vector3(0, 0.05, 0), bowl, Vector3.ZERO, null, 16, "BreakFruitBowl")
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.4
		PropFactory.sphere(root, 0.055, pos + Vector3(cos(a) * radius * 0.30, 0.125 + float(i % 2) * 0.025, sin(a) * radius * 0.30), fruit if i % 2 == 0 else fruit.darkened(0.12), Vector3.ONE, null, "BreakFruit_%d" % i, 10, 6)
