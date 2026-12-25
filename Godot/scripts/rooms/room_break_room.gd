extends "res://scripts/rooms/room_module.gd"
## Salle de pause : kitchenette complète, comptoir des mugs, coin salon, jeux de société,
## vestiaire, tri sélectif et plantes. Les milieux de murs nord/sud (x ≈ 0) et est/ouest
## (z ≈ 0) restent libres pour les ouvertures de passage entre pièces.

const SC := preload("res://scripts/sculpta_asset_library.gd")

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var wall: Color = look.get("wall", Color(0.66, 0.72, 0.76))
	var trim: Color = look.get("trim", accent)
	var brk_wood := Color(0.56, 0.43, 0.30)
	var cream := Color(0.86, 0.82, 0.74)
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
	# Guirlande lumineuse discrète au-dessus du panneau de menu.
	for i in 7:
		var gx := -4.75 + float(i) * 0.42
		var gy := 1.61 - 0.035 * float(i % 3)
		PropFactory.sphere(root, 0.045, Vector3(gx, gy, 3.60), Color(1.0, 0.84, 0.54), Vector3(1.0, 0.8, 1.0), PropFactory.mat(Color(1.0, 0.84, 0.54), 1.2, 0.35), "BreakFairyLight_%d" % i, 10, 6)

func build_decor(world, root: Node3D, accent: Color) -> void:
	var trim: Color = accent
	var wood := Color(0.56, 0.43, 0.30)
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
	# Deux tabourets de comptoir devant la kitchenette, sans bloquer le passage nord.
	for i in 2:
		_add_counter_stool(world, root, Vector3(1.85 + float(i) * 1.55, 0.12, 2.46), Color(0.58, 0.42, 0.28), trim, "BreakCounterStool_%d" % i)
	# Coin salon au sud-ouest : canapé, table basse et jeux.
	world._place_kenney_fit(root, "furniture", "loungeDesignSofa", 1.72, 0.86, 0.86, 0.0, Vector3(-4.95, 0.12, -2.72))
	_add_coffee_table(world, root, Vector3(-4.95, 0.12, -1.58), wood, Color(0.74, 0.60, 0.40), "BreakLoungeTable")
	for i in 3:
		PropFactory.box(root, Vector3(0.26, 0.055, 0.20), Vector3(-5.26 + float(i) * 0.30, 0.53, -1.56), [Color(0.78, 0.34, 0.26), Color(0.26, 0.52, 0.68), Color(0.84, 0.68, 0.30)][i], Vector3(0, 6.0 - float(i) * 9.0, 0), null, "BreakBoardGame_%d" % i)
	PropFactory.cyl(root, 0.055, 0.045, 0.10, Vector3(-4.38, 0.59, -1.50), Color(0.88, 0.86, 0.80), Vector3.ZERO, null, 12, "BreakLoungeMug")
	# Grand meuble à jeux et livres contre le mur ouest, hors passage central.
	world._place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.56, 1.78, 90.0, Vector3(-6.20, 0.12, -2.58))
	for i in 4:
		PropFactory.box(root, Vector3(0.24, 0.20, 0.055), Vector3(-5.88, 0.48 + float(i) * 0.38, -2.82 + float(i % 2) * 0.10), [Color(0.82, 0.42, 0.28), Color(0.28, 0.56, 0.72), Color(0.86, 0.72, 0.34), Color(0.48, 0.66, 0.42)][i], Vector3(0, 90, 0), null, "BreakShelfGame_%d" % i)
	# Petit présentoir sud-est avec jeux de cartes et plante grasse.
	_add_low_shelf(world, root, Vector3(5.72, 0.12, -2.92), wood.darkened(0.08), Color(0.78, 0.70, 0.56), "BreakGameShelf")
	# Vestiaire près de l'angle sud-est (manteaux et sacs).
	_add_coat_rack(world, root, Vector3(3.45, 0.12, -3.10), wood.darkened(0.12), trim, "BreakCoatRack")
	# Station de tri sélectif le long du mur est, au sud du passage.
	_add_bin_station(world, root, Vector3(6.34, 0.12, 2.05), trim, "BreakRecycling")
	# Plantes d'ambiance et corbeille près de la kitchenette.
	world._place_sculta_plant(root, Vector3(6.28, 0.12, 1.12), Color(0.28, 0.66, 0.38), 0.68, 1)
	PropFactory.cyl(root, 0.14, 0.11, 0.34, Vector3(4.15, 0.29, 2.62), Color(0.24, 0.28, 0.32), Vector3.ZERO, null, 12, "BreakWasteBin")
	PropFactory.cyl(root, 0.12, 0.12, 0.02, Vector3(4.15, 0.47, 2.62), Color(0.12, 0.14, 0.17), Vector3.ZERO, null, 12, "BreakWasteBinRim")
	for i in 3:
		PropFactory.cyl(root, 0.065, 0.070, 0.10, Vector3(3.82 + float(i) * 0.16, 0.62, 3.18), [Color(0.90, 0.82, 0.62), Color(0.88, 0.88, 0.84), Color(0.74, 0.82, 0.66)][i], Vector3.ZERO, null, 10, "BreakHerbPot_%d" % i)
		PropFactory.sphere(root, 0.085, Vector3(3.82 + float(i) * 0.16, 0.73, 3.18), Color(0.28, 0.62, 0.34), Vector3(1.0, 0.8, 1.0), null, "BreakHerb_%d" % i, 10, 6)
	# Tapis de porte et patère murale côté sud.
	world._make_room_rug(root, Vector3(3.45, 0, -3.30), 1.70, 0.75, accent.darkened(0.48), accent.lightened(0.18))
	for i in 4:
		PropFactory.cyl(root, 0.030, 0.030, 0.04, Vector3(-1.8 + float(i) * 0.35, 1.22, 3.67), Color(0.72, 0.62, 0.44), Vector3(90, 0, 0), null, 8, "BreakCoatHook_%d" % i)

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

func _add_counter_stool(world, root: Node3D, pos: Vector3, wood: Color, accent: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.035, 0.04, 0.58, pos + Vector3(0, 0.30, 0), Color(0.30, 0.32, 0.35), Vector3.ZERO, null, 10, node_name + "_Post")
	PropFactory.cyl(root, 0.20, 0.22, 0.035, pos + Vector3(0, 0.025, 0), Color(0.26, 0.28, 0.31), Vector3.ZERO, null, 16, node_name + "_Base")
	PropFactory.cyl(root, 0.18, 0.19, 0.07, pos + Vector3(0, 0.62, 0), wood, Vector3.ZERO, null, 16, node_name + "_Seat")
	PropFactory.cyl(root, 0.19, 0.19, 0.025, pos + Vector3(0, 0.59, 0), accent.darkened(0.15), Vector3.ZERO, null, 16, node_name + "_SeatTrim")
	PropFactory.cyl(root, 0.145, 0.145, 0.022, pos + Vector3(0, 0.22, 0), Color(0.44, 0.46, 0.48), Vector3.ZERO, null, 14, node_name + "_Footrest")

func _add_coffee_table(world, root: Node3D, pos: Vector3, wood: Color, top_col: Color, node_name: String) -> void:
	PropFactory.box(root, Vector3(1.15, 0.055, 0.68), pos + Vector3(0, 0.40, 0), top_col, Vector3.ZERO, null, node_name + "_Top")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.055, 0.38, 0.055), pos + Vector3(float(sx) * 0.49, 0.20, float(sz) * 0.27), wood.darkened(0.16), Vector3.ZERO, null, node_name + "_Leg")
	PropFactory.box(root, Vector3(0.92, 0.04, 0.48), pos + Vector3(0, 0.16, 0), wood.darkened(0.06), Vector3.ZERO, null, node_name + "_Shelf")

func _add_low_shelf(world, root: Node3D, pos: Vector3, body: Color, top_col: Color, node_name: String) -> void:
	PropFactory.box(root, Vector3(1.10, 0.62, 0.36), pos + Vector3(0, 0.31, 0), body, Vector3.ZERO, null, node_name + "_Body")
	PropFactory.box(root, Vector3(1.16, 0.05, 0.40), pos + Vector3(0, 0.645, 0), top_col, Vector3.ZERO, null, node_name + "_Top")
	for i in 2:
		world._flat_box(root, Vector3(0.50, 0.24, 0.025), Vector3(pos.x - 0.27 + float(i) * 0.54, pos.y + 0.46, pos.z - 0.185), body.lightened(0.12), null, "%s_Upper_%d" % [node_name, i])
		world._flat_box(root, Vector3(0.50, 0.24, 0.025), Vector3(pos.x - 0.27 + float(i) * 0.54, pos.y + 0.17, pos.z - 0.185), body.lightened(0.08), null, "%s_Lower_%d" % [node_name, i])
	PropFactory.box(root, Vector3(0.30, 0.05, 0.22), pos + Vector3(-0.26, 0.70, 0), Color(0.82, 0.36, 0.28), Vector3(0, 10, 0), null, node_name + "_CardsA")
	PropFactory.box(root, Vector3(0.28, 0.045, 0.20), pos + Vector3(-0.24, 0.745, 0.02), Color(0.86, 0.84, 0.76), Vector3(0, -12, 0), null, node_name + "_CardsB")
	PropFactory.cyl(root, 0.08, 0.10, 0.12, pos + Vector3(0.34, 0.73, 0), Color(0.74, 0.52, 0.36), Vector3.ZERO, null, 12, node_name + "_Pot")
	PropFactory.sphere(root, 0.11, pos + Vector3(0.34, 0.85, 0), Color(0.30, 0.62, 0.36), Vector3(1.0, 0.8, 1.0), null, node_name + "_Plant", 12, 7)

func _add_coat_rack(world, root: Node3D, pos: Vector3, wood: Color, accent: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.24, 0.28, 0.06, pos + Vector3(0, 0.03, 0), wood.darkened(0.25), Vector3.ZERO, null, 14, node_name + "_Base")
	PropFactory.cyl(root, 0.035, 0.045, 1.72, pos + Vector3(0, 0.88, 0), wood, Vector3.ZERO, null, 10, node_name + "_Pole")
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.3
		var hx := cos(a) * 0.22
		var hz := sin(a) * 0.22
		PropFactory.box(root, Vector3(0.30, 0.045, 0.045), pos + Vector3(hx * 0.55, 1.58, hz * 0.55), wood.darkened(0.08), Vector3(0, -rad_to_deg(a), 16), null, node_name + "_Hook_%d" % i)
	PropFactory.sphere(root, 0.065, pos + Vector3(0, 1.78, 0), accent, Vector3.ONE, null, node_name + "_Cap", 12, 7)
	PropFactory.box(root, Vector3(0.36, 0.66, 0.20), pos + Vector3(0.08, 1.18, -0.10), Color(0.26, 0.42, 0.56), Vector3(0, 8, -3), null, node_name + "_CoatA")
	PropFactory.box(root, Vector3(0.34, 0.54, 0.18), pos + Vector3(-0.16, 1.24, 0.06), Color(0.72, 0.48, 0.26), Vector3(0, -18, 4), null, node_name + "_CoatB")
	PropFactory.box(root, Vector3(0.24, 0.26, 0.12), pos + Vector3(0.24, 0.86, 0.17), Color(0.34, 0.36, 0.42), Vector3(0, 28, 0), null, node_name + "_Bag")

func _add_bin_station(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	PropFactory.box(root, Vector3(0.46, 1.10, 0.96), pos + Vector3(0, 0.55, 0), Color(0.58, 0.62, 0.62), Vector3.ZERO, null, node_name + "_Body")
	PropFactory.box(root, Vector3(0.52, 0.06, 1.04), pos + Vector3(0, 1.14, 0), Color(0.36, 0.40, 0.42), Vector3.ZERO, null, node_name + "_Top")
	var cols := [Color(0.26, 0.58, 0.36), Color(0.86, 0.72, 0.26), Color(0.24, 0.46, 0.68)]
	for i in 3:
		var dz := pos.z - 0.30 + float(i) * 0.30
		world._flat_box(root, Vector3(0.03, 0.62, 0.24), Vector3(pos.x - 0.238, pos.y + 0.62, dz), cols[i], null, "%s_Door_%d" % [node_name, i])
		world._flat_box(root, Vector3(0.035, 0.07, 0.14), Vector3(pos.x - 0.255, pos.y + 0.92, dz), Color(0.10, 0.12, 0.14), null, "%s_Slot_%d" % [node_name, i])
		world._flat_box(root, Vector3(0.025, 0.032, 0.14), Vector3(pos.x - 0.262, pos.y + 0.66, dz), Color(0.90, 0.92, 0.92), null, "%s_Label_%d" % [node_name, i])
	world._flat_box(root, Vector3(0.50, 0.05, 1.00), Vector3(pos.x, pos.y + 1.19, pos.z), accent, null, node_name + "_AccentBand")
