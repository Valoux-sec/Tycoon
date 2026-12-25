extends "res://scripts/rooms/room_module.gd"
## Zone de livraison : quai couvert, porte sectionnelle, marquages, camionnette de
## livraison, transpalette, casiers à colis, table de tri, trottoir et mobilier urbain,
## palettes, colis, supports de tri, plantations et éclairage extérieur.

func lot_slab_colors() -> Dictionary:
	return {"base": Color(0.27, 0.29, 0.32), "deck": Color(0.40, 0.43, 0.46)}

func build_lot(world, root: Node3D, look: Dictionary) -> void:
	var accent: Color = look.get("trim", Color(0.96, 0.68, 0.24))
	var white := Color(0.88, 0.90, 0.91)
	var dark := Color(0.11, 0.12, 0.14)
	PropFactory.box(root, Vector3(12.6, 0.16, 1.30), Vector3(0.0, 0.19, 3.0), Color(0.62, 0.64, 0.65), Vector3.ZERO, null, "DockPlatform")
	world._flat_box(root, Vector3(12.4, 0.018, 0.16), Vector3(0.0, 0.118, 2.32), accent, null, "DockHazardStrip")
	for i in 9:
		world._flat_box(root, Vector3(0.55, 0.012, 0.18), Vector3(-5.6 + float(i) * 1.4, 0.129, 2.32), dark, null, "DockHazardHatch_%d" % i, Vector3(0, 28.0, 0))
	# Porte sectionnelle de service sur la façade nord.
	PropFactory.box(root, Vector3(4.25, 2.20, 0.12), Vector3(1.7, 1.37, 3.40), Color(0.40, 0.44, 0.48), Vector3.ZERO, null, "DockRollDoor")
	for i in 5:
		world._flat_box(root, Vector3(3.95, 0.045, 0.13), Vector3(1.7, 0.52 + float(i) * 0.42, 3.325), Color(0.28, 0.31, 0.35), null, "DockRollDoorSlat_%d" % i)
	for sx in [-0.50, 3.90]:
		PropFactory.box(root, Vector3(0.16, 2.42, 0.20), Vector3(float(sx), 1.48, 3.36), Color(0.20, 0.23, 0.27), Vector3.ZERO, null, "DockDoorJamb")
	PropFactory.box(root, Vector3(4.72, 0.20, 0.24), Vector3(1.7, 2.68, 3.36), accent, Vector3.ZERO, null, "DockDoorHeader")
	world._flat_box(root, Vector3(1.10, 0.09, 0.03), Vector3(1.7, 2.68, 3.225), Color(0.14, 0.16, 0.18), null, "DockDoorHeaderInset")
	var lamp_mat := PropFactory.mat(Color(0.55, 0.88, 0.62), 1.1, 0.35)
	world._flat_box(root, Vector3(0.16, 0.16, 0.08), Vector3(4.35, 2.35, 3.30), Color(0.55, 0.88, 0.62), lamp_mat, "DockSignalLight")
	# Auvent de quai, éclairage et gouttière.
	_add_dock_canopy(world, root, accent)
	# Buteurs, niveleur et potelets de quai.
	for bx in [-4.9, -2.4, 4.9, 5.8]:
		_add_dock_bumper(root, Vector3(float(bx), 0.11, 2.28), accent, "DockBumper_%d" % int(absf(float(bx)) * 10.0))
	PropFactory.box(root, Vector3(1.56, 0.045, 0.34), Vector3(1.7, 0.155, 2.17), Color(0.30, 0.33, 0.36), Vector3(8, 0, 0), null, "DockLeveler")
	world._flat_box(root, Vector3(1.66, 0.018, 0.065), Vector3(1.7, 0.185, 2.01), accent, null, "DockLevelerLip", Vector3(8, 0, 0))
	for i in 5:
		world._flat_box(root, Vector3(0.26, 0.012, 0.30), Vector3(1.10 + float(i) * 0.30, 0.19, 2.18), Color(0.18, 0.20, 0.22), null, "DockLevelerTread_%d" % i, Vector3(8, 0, 0))
	for bx in [-6.12, 6.12]:
		_add_quay_post(root, Vector3(float(bx), 0.11, 2.26), accent, "DockQuayPost_%d" % int((float(bx) + 10.0) * 10.0))
	# Palettes, colis et cônes historiques.
	_make_delivery_pallet(world, root, Vector3(2.15, 0.11, -1.25), 8.0, 0, "DockPalletA")
	_make_delivery_pallet(world, root, Vector3(4.35, 0.11, -2.15), -12.0, 1, "DockPalletB")
	for i in 3:
		_add_dock_cone(world, root, Vector3(-0.6 + float(i) * 1.25, 0.11, 1.95), accent, i)
	# Liaison peinte : +X puis +Z vers le coin nord-est.
	world._add_floor_chevrons(root, Vector3(2.35, 0.0, 0.45), Vector3(1.0, 0.0, 0.0), 4, accent, "DockLinkX", 0.62, 0.124)
	world._add_floor_chevrons(root, Vector3(5.75, 0.0, 0.95), Vector3(0.0, 0.0, 1.0), 4, accent, "DockLinkZ", 0.58, 0.124)
	world._add_floor_chevrons(root, Vector3(3.6, 0.0, -3.0), Vector3(-1.0, 0.0, 0.0), 2, accent.darkened(0.10), "DockExitChevron", 0.58, 0.124)
	# Zone de dépose historique.
	world._flat_box(root, Vector3(2.6, 0.010, 0.10), Vector3(2.15, 0.118, -2.35), white, null, "DockZoneEdgeN")
	world._flat_box(root, Vector3(2.6, 0.010, 0.10), Vector3(2.15, 0.118, -0.35), white, null, "DockZoneEdgeS")
	world._flat_box(root, Vector3(0.10, 0.010, 2.0), Vector3(0.85, 0.118, -1.35), white, null, "DockZoneEdgeW")
	world._flat_box(root, Vector3(0.10, 0.010, 2.0), Vector3(3.45, 0.118, -1.35), white, null, "DockZoneEdgeE")
	world._flat_box(root, Vector3(0.58, 0.012, 0.58), Vector3(1.45, 0.120, -1.30), accent.darkened(0.22), null, "DockDropSymbol")
	world._flat_box(root, Vector3(0.36, 0.014, 0.10), Vector3(1.45, 0.125, -1.30), white, null, "DockDropArrow")
	for i in 2:
		world._flat_box(root, Vector3(0.10, 0.014, 0.20), Vector3(1.34 + float(i) * 0.22, 0.125, -1.30), white, null, "DockDropArrowTip_%d" % i, Vector3(0, 45.0 if i == 0 else -45.0, 0))
	# Trottoir sud et bordures.
	_build_sidewalk(world, root, Vector3(3.2, 0.11, -3.56), 6.7, 0.22, "DockSidewalkS")
	_build_access_road(world, root, accent)
	# Camionnette de livraison à l'ouest, transpalette et caisses.
	_add_delivery_van(world, root, Vector3(-3.60, 0.115, 0.15), 180.0, accent, "DockDeliveryVan")
	_add_hand_truck(world, root, Vector3(0.62, 0.11, 1.00), 24.0, Color(0.72, 0.32, 0.24), Color(0.30, 0.33, 0.37), accent, "DockHandTruck")
	_add_crate_stack(world, root, Vector3(-2.87, 0.27, 3.08), accent, "DockCrateStackNW")
	_add_crate_stack(world, root, Vector3(-4.22, 0.27, 3.08), accent, "DockCrateStackW")
	# Casiers à colis le long du bord est.
	_add_parcel_lockers(world, root, Vector3(6.34, 0.11, -1.72), accent, "DockParcelLockers")
	# Table de tri au sud-est avec colis, ruban adhésif et imprimante d'étiquettes.
	_add_packing_table(world, root, Vector3(5.28, 0.11, -3.08), accent, "DockPackingTable")
	# Jardinières, panneau, totem, corbeille et lampadaires.
	add_lot_planter(world, root, 1.55, -3.24, 0.94, 0.44, Color(0.25, 0.60, 0.36), 1, "DockPlanterS")
	add_lot_planter(world, root, 6.26, 3.18, 0.62, 0.60, Color(0.24, 0.58, 0.38), 2, "DockPlanterNE")
	for i in 3:
		_add_flower_cluster(root, Vector3(1.28 + float(i) * 0.26, 0.35, -3.24), [Color(0.94, 0.78, 0.32), Color(0.92, 0.46, 0.36), Color(0.76, 0.54, 0.86)][i], i + 4)
	_add_delivery_sign(world, root, Vector3(0.25, 0.11, -3.25), accent, "DockSign")
	_add_info_totem(world, root, Vector3(0.32, 0.11, -1.24), accent, "DockInfoTotem")
	_add_litter_bin(root, Vector3(3.42, 0.11, -3.12), Color(0.24, 0.30, 0.34), accent, "DockBin")
	add_lot_lamp(world, root, -1.42, 2.92, accent, "DockLampW")
	add_lot_lamp(world, root, 6.14, 0.18, accent, "DockLampE")
	# Petits colis égarés près du quai.
	_add_loose_parcel(world, root, Vector3(0.75, 0.11, 0.10), accent, 14.0, 0, "DockLooseParcelA")
	_add_loose_parcel(world, root, Vector3(4.96, 0.11, -0.58), accent, -18.0, 1, "DockLooseParcelB")

func _build_access_road(world, root: Node3D, accent: Color) -> void:
	var road := Node3D.new()
	road.name = "DeliveryAccess"
	root.add_child(road)
	# Le revêtement passe au-dessus du trottoir. Seul le quai débloqué
	# possède une voie vers la limite sud de la carte.
	PropFactory.box(road, Vector3(6.6, 0.22, 22.38), Vector3(-3.6, 0.0, -14.85), Color(0.205, 0.257, 0.31))
	for side in [-1, 1]:
		PropFactory.box(road, Vector3(0.16, 0.05, 22.38), Vector3(-3.6 + side * 3.24, 0.12, -14.85), Color(0.61, 0.69, 0.70))
		world._flat_box(road, Vector3(0.08, 0.01, 22.30), Vector3(-3.6 + side * 3.06, 0.116, -14.85), accent, null, "RoadEdge")
	for i in 11:
		world._flat_box(road, Vector3(0.08, 0.01, 0.84), Vector3(-3.60, 0.116, -4.43 - i * 2.0), Color(0.85, 0.86, 0.84), null, "RoadCenter")
	world._add_floor_chevrons(road, Vector3(-5.4, 0, -6.6), Vector3.BACK, 3, accent, "Arrival", 0.63, 0.124)
	world._add_floor_chevrons(road, Vector3(-1.8, 0, -5.3), Vector3.FORWARD, 3, accent, "Departure", 0.63, 0.124)
	var parcel := Node3D.new()
	parcel.name = "DockTransfer"
	parcel.visible = false
	root.add_child(parcel)
	PropFactory.box(parcel, Vector3(0.64, 0.48, 0.58), Vector3(0, 0.24, 0), Color(0.75, 0.49, 0.24))
	PropFactory.box(parcel, Vector3(0.14, 0.50, 0.60), Vector3(0, 0.24, 0), Color(1.0, 0.83, 0.51))

func accent_light_positions() -> Array:
	return [Vector3(1.7, 2.45, 2.60), Vector3(-1.42, 2.4, 2.92), Vector3(6.14, 2.4, 0.18)]

func _add_dock_canopy(world, root: Node3D, accent: Color) -> void:
	var frame := Color(0.22, 0.26, 0.30)
	var canopy_col := accent.darkened(0.42)
	for sx in [-0.74, 4.14]:
		PropFactory.box(root, Vector3(0.12, 2.66, 0.12), Vector3(float(sx), 1.60, 2.46), frame, Vector3.ZERO, null, "DockCanopyPost")
		PropFactory.box(root, Vector3(0.26, 0.10, 0.26), Vector3(float(sx), 0.31, 2.46), Color(0.32, 0.35, 0.38), Vector3.ZERO, null, "DockCanopyPostFoot")
		PropFactory.box(root, Vector3(0.07, 0.92, 0.07), Vector3(float(sx), 2.58, 2.78), frame, Vector3(38, 0, 0), null, "DockCanopyBrace")
	PropFactory.box(root, Vector3(5.12, 0.11, 0.14), Vector3(1.70, 2.93, 2.46), frame, Vector3.ZERO, null, "DockCanopyFrontBeam")
	PropFactory.box(root, Vector3(5.12, 0.11, 0.14), Vector3(1.70, 3.04, 3.44), frame, Vector3.ZERO, null, "DockCanopyBackBeam")
	PropFactory.box(root, Vector3(5.34, 0.075, 1.46), Vector3(1.70, 3.01, 2.94), canopy_col, Vector3(5, 0, 0), null, "DockCanopyRoof")
	PropFactory.box(root, Vector3(5.38, 0.045, 0.10), Vector3(1.70, 2.995, 2.21), accent.darkened(0.12), Vector3(5, 0, 0), null, "DockCanopyEdgeTrim")
	for i in 4:
		world._flat_box(root, Vector3(1.18, 0.012, 1.32), Vector3(-0.32 + float(i) * 1.34, 3.048 - 0.02 * float(i % 2), 2.94), canopy_col.lightened(0.07 * float(i % 2)), null, "DockCanopySeam_%d" % i, Vector3(5, 0, 0))
	# Luminaire linéaire sous l'auvent.
	var led_glow := Color(1.0, 0.88, 0.66)
	PropFactory.box(root, Vector3(4.36, 0.055, 0.13), Vector3(1.70, 2.86, 2.46), frame, Vector3.ZERO, null, "DockCanopyLightHousing")
	world._flat_box(root, Vector3(4.12, 0.035, 0.085), Vector3(1.70, 2.825, 2.46), Color(1.0, 0.90, 0.72), PropFactory.mat(led_glow, 1.35, 0.3), "DockCanopyLightBar")
	# Gouttière et descente d'eau pluviale.
	PropFactory.box(root, Vector3(5.40, 0.075, 0.075), Vector3(1.70, 2.96, 2.17), Color(0.30, 0.33, 0.36), Vector3.ZERO, null, "DockCanopyGutter")
	PropFactory.cyl(root, 0.032, 0.032, 2.46, Vector3(4.28, 1.58, 2.20), Color(0.30, 0.33, 0.36), Vector3.ZERO, null, 8, "DockDownspout")

func _add_dock_bumper(root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	PropFactory.box(root, Vector3(0.34, 0.30, 0.14), pos + Vector3(0, 0.15, 0), Color(0.12, 0.13, 0.15), Vector3.ZERO, null, node_name + "_Rubber")
	for i in 2:
		PropFactory.box(root, Vector3(0.34, 0.045, 0.15), pos + Vector3(0, 0.08 + float(i) * 0.14, 0), accent, Vector3.ZERO, null, "%s_Band_%d" % [node_name, i])

func _add_quay_post(root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.13, 0.16, 0.045, pos + Vector3(0, 0.022, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, 12, node_name + "_Base")
	PropFactory.cyl(root, 0.062, 0.072, 0.78, pos + Vector3(0, 0.43, 0), Color(0.94, 0.72, 0.22), Vector3.ZERO, null, 12, node_name + "_Post")
	for i in 2:
		PropFactory.cyl(root, 0.073, 0.073, 0.11, pos + Vector3(0, 0.40 + float(i) * 0.27, 0), Color(0.12, 0.13, 0.15), Vector3.ZERO, null, 12, node_name + "_Stripe_%d" % i)
	PropFactory.sphere(root, 0.082, pos + Vector3(0, 0.85, 0), accent, Vector3.ONE, null, node_name + "_Reflector", 12, 7)

func _build_sidewalk(world, root: Node3D, center: Vector3, length: float, depth: float, prefix: String) -> void:
	PropFactory.box(root, Vector3(length, 0.085, depth), center + Vector3(0, 0.0425, 0), Color(0.60, 0.63, 0.65), Vector3.ZERO, null, prefix + "_Curb")
	world._flat_box(root, Vector3(length - 0.08, 0.022, depth - 0.075), center + Vector3(0, 0.098, 0), Color(0.72, 0.74, 0.75), null, prefix + "_Deck")
	var n := int(round(length / 1.26))
	for i in range(1, n):
		var jx := center.x - length * 0.5 + float(i) * (length / float(n))
		world._flat_box(root, Vector3(0.032, 0.008, depth - 0.09), Vector3(jx, 0.112, center.z), Color(0.44, 0.48, 0.51), null, "%s_Joint_%d" % [prefix, i])
	world._flat_box(root, Vector3(length, 0.018, 0.045), center + Vector3(0, 0.035, depth * 0.5), Color(0.88, 0.76, 0.44), null, prefix + "_KerbEdge")

func _make_delivery_pallet(world, root: Node3D, pos: Vector3, yaw_deg: float, variant: int, prefix: String) -> void:
	var holder := Node3D.new()
	holder.name = prefix
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var wood := Color(0.60, 0.47, 0.32)
	var wood_dark := Color(0.48, 0.37, 0.25)
	PropFactory.box(holder, Vector3(0.95, 0.08, 0.78), Vector3(0, 0.04, 0), wood_dark, Vector3.ZERO, null, "PalletBase")
	for sx in [-0.36, 0.0, 0.36]:
		PropFactory.box(holder, Vector3(0.08, 0.11, 0.76), Vector3(float(sx), 0.145, 0), wood, Vector3.ZERO, null, "PalletBeam")
	PropFactory.box(holder, Vector3(0.98, 0.04, 0.80), Vector3(0, 0.215, 0), wood, Vector3.ZERO, null, "PalletDeck")
	var c0 := Color(0.68, 0.55, 0.38)
	var c1 := Color(0.62, 0.50, 0.35)
	var c2 := Color(0.72, 0.60, 0.43)
	if variant == 0:
		PropFactory.box(holder, Vector3(0.70, 0.48, 0.58), Vector3(-0.04, 0.475, 0.0), c0, Vector3.ZERO, null, "PalletCartonA")
		PropFactory.box(holder, Vector3(0.42, 0.32, 0.42), Vector3(0.22, 0.875, -0.02), c1, Vector3(0, 12, 0), null, "PalletCartonB")
		world._flat_box(holder, Vector3(0.72, 0.05, 0.60), Vector3(-0.04, 0.475, 0.0), Color(0.86, 0.82, 0.70), null, "PalletTapeA")
	else:
		PropFactory.box(holder, Vector3(0.46, 0.38, 0.56), Vector3(-0.20, 0.425, 0.0), c2, Vector3.ZERO, null, "PalletCartonA")
		PropFactory.box(holder, Vector3(0.42, 0.34, 0.54), Vector3(0.26, 0.405, 0.02), c1, Vector3(0, -6, 0), null, "PalletCartonB")
		PropFactory.box(holder, Vector3(0.34, 0.26, 0.40), Vector3(0.02, 0.745, -0.02), c0, Vector3.ZERO, null, "PalletCartonC")
		world._flat_box(holder, Vector3(0.40, 0.035, 0.56), Vector3(0.26, 0.59, 0.02), Color(0.86, 0.82, 0.70), null, "PalletTapeB")

func _add_dock_cone(world, root: Node3D, pos: Vector3, color: Color, idx: int) -> void:
	PropFactory.box(root, Vector3(0.34, 0.04, 0.34), pos + Vector3(0, 0.02, 0), Color(0.16, 0.17, 0.19), Vector3.ZERO, null, "DockConeBase_%d" % idx)
	PropFactory.cyl(root, 0.05, 0.14, 0.48, pos + Vector3(0, 0.28, 0), color, Vector3.ZERO, null, 10, "DockCone_%d" % idx)
	PropFactory.cyl(root, 0.095, 0.11, 0.07, pos + Vector3(0, 0.28, 0), Color(0.92, 0.93, 0.93), Vector3.ZERO, null, 10, "DockConeBand_%d" % idx)

func _add_delivery_van(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color, node_name: String) -> void:
	var van := Node3D.new()
	van.name = node_name
	van.position = pos
	van.rotation_degrees.y = yaw_deg
	root.add_child(van)
	var body := Color(0.90, 0.91, 0.90)
	var dark := Color(0.17, 0.20, 0.24)
	var glass := Color(0.20, 0.30, 0.38)
	var glass_mat := PropFactory.mat(glass, 0.08, 0.12)
	# Caisse cargo, cabine et nez.
	PropFactory.box(van, Vector3(2.32, 1.72, 1.76), Vector3(0.46, 1.42, 0), body, Vector3.ZERO, null, node_name + "_CargoBox")
	PropFactory.box(van, Vector3(0.98, 1.26, 1.70), Vector3(-1.22, 1.20, 0), body.lightened(0.04), Vector3.ZERO, null, node_name + "_Cab")
	PropFactory.box(van, Vector3(0.42, 0.64, 1.66), Vector3(-1.80, 0.86, 0), body.darkened(0.04), Vector3.ZERO, null, node_name + "_Nose")
	PropFactory.box(van, Vector3(3.52, 0.16, 1.60), Vector3(-0.05, 0.46, 0), dark, Vector3.ZERO, null, node_name + "_Chassis")
	# Vitrage cabine, pare-brise et rétroviseurs.
	for sz in [-1.0, 1.0]:
		PropFactory.box(van, Vector3(0.58, 0.46, 0.025), Vector3(-1.18, 1.42, float(sz) * 0.865), Color.WHITE, Vector3.ZERO, glass_mat, node_name + "_CabWindow")
		PropFactory.box(van, Vector3(0.16, 0.22, 0.13), Vector3(-1.54, 1.36, float(sz) * 1.00), dark, Vector3.ZERO, null, node_name + "_Mirror")
	PropFactory.box(van, Vector3(0.04, 0.56, 1.52), Vector3(-1.72, 1.46, 0), Color.WHITE, Vector3(0, 0, -18), glass_mat, node_name + "_Windshield")
	PropFactory.box(van, Vector3(0.04, 0.44, 1.50), Vector3(-1.715, 1.54, 0), accent.darkened(0.10), Vector3(0, 0, 0), null, node_name + "_WindshieldVisor")
	# Portes arrière et poignées.
	PropFactory.box(van, Vector3(0.035, 1.38, 0.84), Vector3(1.63, 1.42, -0.44), body.darkened(0.05), Vector3.ZERO, null, node_name + "_RearDoorL")
	PropFactory.box(van, Vector3(0.035, 1.38, 0.84), Vector3(1.63, 1.42, 0.44), body.darkened(0.05), Vector3.ZERO, null, node_name + "_RearDoorR")
	for sz in [-0.22, 0.22]:
		PropFactory.box(van, Vector3(0.04, 0.16, 0.055), Vector3(1.66, 1.26, float(sz)), dark, Vector3.ZERO, null, node_name + "_RearHandle")
	# Livrée orange, bandes et colis stylisés sans texte.
	PropFactory.box(van, Vector3(2.28, 0.20, 0.03), Vector3(0.46, 0.96, -0.895), accent, Vector3.ZERO, null, node_name + "_LiveryStripeL")
	PropFactory.box(van, Vector3(2.28, 0.20, 0.03), Vector3(0.46, 0.96, 0.895), accent, Vector3.ZERO, null, node_name + "_LiveryStripeR")
	PropFactory.box(van, Vector3(0.62, 0.20, 0.03), Vector3(0.76, 1.74, -0.898), accent.darkened(0.10), Vector3.ZERO, null, node_name + "_LiveryBandL")
	PropFactory.box(van, Vector3(0.62, 0.20, 0.03), Vector3(0.76, 1.74, 0.898), accent.darkened(0.10), Vector3.ZERO, null, node_name + "_LiveryBandR")
	for sz in [-1.0, 1.0]:
		PropFactory.box(van, Vector3(0.44, 0.30, 0.035), Vector3(0.72, 1.68, float(sz) * 0.898), Color(0.30, 0.42, 0.52), Vector3.ZERO, null, node_name + "_LogoBox")
		world._flat_box(van, Vector3(0.32, 0.055, 0.045), Vector3(0.72, 1.68, float(sz) * 0.905), Color(0.94, 0.95, 0.94), null, node_name + "_LogoLine", Vector3(0, 0, 0))
	PropFactory.box(van, Vector3(0.30, 0.13, 0.04), Vector3(0.25, 1.25, -0.895), accent.lightened(0.25), Vector3.ZERO, null, node_name + "_ChevronL")
	PropFactory.box(van, Vector3(0.30, 0.13, 0.04), Vector3(0.25, 1.25, 0.895), accent.lightened(0.25), Vector3.ZERO, null, node_name + "_ChevronR")
	# Roues avant et arrière.
	for sx in [-1.18, 1.10]:
		for sz in [-1.0, 1.0]:
			var axle := Node3D.new()
			axle.position = Vector3(float(sx), 0.34, float(sz) * 0.82)
			axle.set_meta("axle", true)
			van.add_child(axle)
			PropFactory.cyl(axle, 0.34, 0.34, 0.20, Vector3.ZERO, Color(0.10, 0.11, 0.13), Vector3(90, 0, 0), null, 12, node_name + "_Tire")
			PropFactory.cyl(axle, 0.18, 0.18, 0.22, Vector3.ZERO, Color(0.62, 0.65, 0.68), Vector3(90, 0, 0), null, 10, node_name + "_Rim")
			PropFactory.box(axle, Vector3(0.27, 0.055, 0.022), Vector3(0, 0, float(sz) * 0.114), dark)
	# Boucliers, phares, feux, plaque et gyrophare.
	for sx in [-1.0, 1.0]:
		PropFactory.box(van, Vector3(0.13, 0.20, 1.70), Vector3(float(sx) * 1.94, 0.50, 0), dark, Vector3.ZERO, null, node_name + "_Bumper")
	for sz in [-1.0, 1.0]:
		PropFactory.box(van, Vector3(0.06, 0.17, 0.30), Vector3(-1.97, 0.82, float(sz) * 0.56), Color(1.0, 0.95, 0.78), Vector3.ZERO, PropFactory.mat(Color(1.0, 0.94, 0.76), 0.95, 0.3), node_name + "_Headlight")
		PropFactory.box(van, Vector3(0.055, 0.16, 0.20), Vector3(1.66, 1.48, float(sz) * 0.78), Color(0.78, 0.20, 0.20), Vector3.ZERO, PropFactory.mat(Color(0.95, 0.28, 0.22), 0.5, 0.3), node_name + "_TailLight")
	PropFactory.box(van, Vector3(0.035, 0.12, 0.46), Vector3(-1.995, 0.48, 0), Color(0.88, 0.89, 0.88), Vector3.ZERO, null, node_name + "_PlateF")
	PropFactory.box(van, Vector3(0.035, 0.12, 0.46), Vector3(1.70, 0.50, 0), Color(0.88, 0.89, 0.88), Vector3.ZERO, null, node_name + "_PlateR")
	PropFactory.cyl(van, 0.085, 0.10, 0.10, Vector3(-1.20, 1.88, 0), accent, Vector3.ZERO, null, 12, node_name + "_Beacon")
	PropFactory.box(van, Vector3(0.48, 0.05, 1.72), Vector3(-1.20, 1.785, 0), body.darkened(0.10), Vector3.ZERO, null, node_name + "_CabRoof")
	for i in 3:
		PropFactory.box(van, Vector3(0.05, 0.05, 1.74), Vector3(0.98 + float(i) * 0.20, 2.29 + 0.0, 0), Color(0.72, 0.74, 0.75), Vector3.ZERO, null, "DockVanRail_%d" % i)

func _add_hand_truck(world, root: Node3D, pos: Vector3, yaw_deg: float, frame_col: Color, metal: Color, accent: Color, node_name: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	for sz in [-0.22, 0.22]:
		PropFactory.box(holder, Vector3(0.045, 1.08, 0.045), Vector3(0.0, 0.64, float(sz)), frame_col, Vector3(-8, 0, 0), null, node_name + "_Rail")
		PropFactory.cyl(holder, 0.16, 0.16, 0.07, Vector3(-0.12, 0.16, float(sz) * 1.28), Color(0.10, 0.11, 0.13), Vector3(0, 0, 90), null, 14, node_name + "_Wheel")
		PropFactory.cyl(holder, 0.06, 0.06, 0.08, Vector3(-0.12, 0.16, float(sz) * 1.28), metal, Vector3(0, 0, 90), null, 10, node_name + "_Hub")
	PropFactory.box(holder, Vector3(0.44, 0.04, 0.56), Vector3(-0.20, 0.12, 0), metal, Vector3(0, 0, -6), null, node_name + "_ToePlate")
	for i in 3:
		PropFactory.box(holder, Vector3(0.045, 0.045, 0.49), Vector3(0.02, 0.52 + float(i) * 0.26, 0), metal, Vector3.ZERO, null, "%s_Step_%d" % [node_name, i])
	PropFactory.box(holder, Vector3(0.055, 0.055, 0.52), Vector3(0.10, 1.18, 0), accent, Vector3(0, 0, 0), null, node_name + "_Handle")
	PropFactory.box(holder, Vector3(0.62, 0.50, 0.52), Vector3(-0.20, 0.48, 0), Color(0.70, 0.58, 0.42), Vector3(0, 0, -6), null, node_name + "_Carton")
	world._flat_box(holder, Vector3(0.63, 0.07, 0.54), Vector3(-0.20, 0.48, 0), Color(0.86, 0.82, 0.70), null, node_name + "_Tape")

func _add_crate_stack(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	root.add_child(holder)
	var wood := Color(0.62, 0.50, 0.34)
	var wood_d := Color(0.48, 0.38, 0.25)
	PropFactory.box(holder, Vector3(0.76, 0.48, 0.66), Vector3(0, 0.24, 0), wood, Vector3(0, 0, 0), null, node_name + "_CrateA")
	for i in 3:
		world._flat_box(holder, Vector3(0.79, 0.045, 0.69), Vector3(0, 0.10 + float(i) * 0.16, 0), wood_d, null, "%s_SlatA_%d" % [node_name, i])
	PropFactory.box(holder, Vector3(0.62, 0.38, 0.54), Vector3(0.04, 0.67, 0.0), wood.lightened(0.06), Vector3(0, 8, 0), null, node_name + "_CrateB")
	world._flat_box(holder, Vector3(0.64, 0.055, 0.56), Vector3(0.04, 0.67, 0.0), accent.darkened(0.15), null, node_name + "_CrateBand", Vector3(0, 8, 0))
	PropFactory.box(holder, Vector3(0.36, 0.24, 0.34), Vector3(-0.04, 0.98, 0.02), Color(0.70, 0.58, 0.42), Vector3(0, -10, 0), null, node_name + "_CartonTop")

func _add_parcel_lockers(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	root.add_child(holder)
	var body := Color(0.32, 0.38, 0.42)
	var door_cols := [Color(0.44, 0.58, 0.62), Color(0.52, 0.62, 0.58), Color(0.40, 0.50, 0.60), Color(0.58, 0.60, 0.54), Color(0.46, 0.54, 0.50), Color(0.38, 0.50, 0.58)]
	PropFactory.box(holder, Vector3(0.42, 1.84, 1.76), Vector3(0, 0.92, 0), body, Vector3.ZERO, null, node_name + "_Body")
	PropFactory.box(holder, Vector3(0.48, 0.08, 1.82), Vector3(0, 1.88, 0), Color(0.20, 0.24, 0.28), Vector3.ZERO, null, node_name + "_Roof")
	PropFactory.box(holder, Vector3(0.26, 0.16, 1.80), Vector3(0, 2.00, 0), accent.darkened(0.12), Vector3.ZERO, null, node_name + "_Header")
	world._flat_box(holder, Vector3(0.02, 0.08, 0.82), Vector3(-0.25, 2.00, 0), Color(0.90, 0.92, 0.92), null, node_name + "_HeaderBand")
	# Trois colonnes de portes, hauteurs variées (casiers S/M/L).
	var widths := [0.52, 0.52, 0.52]
	var heights := [[0.36, 0.36, 0.48, 0.36], [0.36, 0.48, 0.36, 0.36], [0.48, 0.36, 0.36, 0.36]]
	for c in 3:
		var cz := -0.58 + float(c) * 0.58
		var cy := 0.16
		for r in 4:
			var hh: float = float(heights[c][r])
			var col: Color = door_cols[(c * 2 + r) % door_cols.size()]
			world._flat_box(holder, Vector3(0.03, hh - 0.035, float(widths[c]) - 0.045), Vector3(-0.222, cy + hh * 0.5, cz), col, null, "%s_Door_%d_%d" % [node_name, c, r])
			PropFactory.box(holder, Vector3(0.035, 0.04, 0.12), Vector3(-0.245, cy + hh * 0.55, cz + 0.14), Color(0.12, 0.14, 0.16), Vector3.ZERO, null, "%s_Handle_%d_%d" % [node_name, c, r])
			world._flat_box(holder, Vector3(0.025, 0.045, 0.15), Vector3(-0.242, cy + hh - 0.075, cz - 0.10), Color(0.88, 0.90, 0.90), null, "%s_Tag_%d_%d" % [node_name, c, r])
			cy += hh
	# Écran de contrôle et lecteur de codes sur la colonne nord.
	PropFactory.box(holder, Vector3(0.06, 0.34, 0.30), Vector3(-0.245, 1.30, 0.72), Color(0.10, 0.13, 0.16), Vector3.ZERO, null, node_name + "_Console")
	world._flat_box(holder, Vector3(0.03, 0.20, 0.22), Vector3(-0.282, 1.33, 0.72), Color(0.46, 0.86, 0.82), PropFactory.mat(Color(0.46, 0.86, 0.82), 0.65, 0.3), node_name + "_ConsoleScreen")
	PropFactory.box(holder, Vector3(0.035, 0.06, 0.16), Vector3(-0.282, 1.13, 0.72), accent, Vector3.ZERO, null, node_name + "_Scanner")
	PropFactory.box(holder, Vector3(0.46, 0.08, 1.72), Vector3(0, 0.04, 0), Color(0.18, 0.20, 0.23), Vector3.ZERO, null, node_name + "_Base")
	for i in 2:
		PropFactory.box(holder, Vector3(0.05, 0.08, 0.80), Vector3(-0.27, 2.10 - float(i) * 0.0, -0.40 + float(i) * 0.80), Color(0.26, 0.30, 0.34), Vector3.ZERO, null, "%s_CanopyArm_%d" % [node_name, i])

func _add_packing_table(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	PropFactory.box(root, Vector3(1.46, 0.07, 0.56), pos + Vector3(0, 0.86, 0), Color(0.72, 0.74, 0.74), Vector3.ZERO, null, node_name + "_Top")
	PropFactory.box(root, Vector3(1.48, 0.035, 0.58), pos + Vector3(0, 0.895, 0), accent.darkened(0.28), Vector3.ZERO, null, node_name + "_TopEdge")
	for sx in [-0.62, 0.62]:
		for sz in [-0.20, 0.20]:
			PropFactory.box(root, Vector3(0.06, 0.82, 0.06), pos + Vector3(float(sx), 0.41, float(sz)), Color(0.30, 0.33, 0.37), Vector3.ZERO, null, node_name + "_Leg")
	PropFactory.box(root, Vector3(1.26, 0.04, 0.44), pos + Vector3(0, 0.26, 0), Color(0.46, 0.50, 0.52), Vector3.ZERO, null, node_name + "_LowerShelf")
	PropFactory.box(root, Vector3(0.48, 0.36, 0.40), pos + Vector3(-0.38, 1.08, 0.0), Color(0.70, 0.58, 0.42), Vector3(0, 7, 0), null, node_name + "_ParcelA")
	world._flat_box(root, Vector3(0.50, 0.07, 0.42), pos + Vector3(-0.38, 1.08, 0.0), Color(0.86, 0.82, 0.70), null, node_name + "_TapeA", Vector3(0, 7, 0))
	PropFactory.box(root, Vector3(0.32, 0.24, 0.30), pos + Vector3(-0.36, 1.385, 0.01), Color(0.64, 0.52, 0.38), Vector3(0, -8, 0), null, node_name + "_ParcelB")
	world._flat_box(root, Vector3(0.62, 0.012, 0.06), pos + Vector3(0.10, 0.936, -0.06), Color(0.88, 0.84, 0.72), null, node_name + "_LabelStrip")
	PropFactory.cyl(root, 0.075, 0.075, 1.08, pos + Vector3(0.26, 0.955, 0.08), Color(0.82, 0.68, 0.28), Vector3(0, 0, 90), null, 14, node_name + "_TapeRoll")
	PropFactory.cyl(root, 0.04, 0.04, 1.16, pos + Vector3(0.26, 0.955, 0.08), Color(0.24, 0.26, 0.28), Vector3(0, 0, 90), null, 10, node_name + "_TapeCore")
	PropFactory.box(root, Vector3(0.26, 0.24, 0.22), pos + Vector3(0.52, 1.01, 0.05), Color(0.18, 0.20, 0.23), Vector3.ZERO, null, node_name + "_LabelPrinter")
	world._flat_box(root, Vector3(0.18, 0.04, 0.03), pos + Vector3(0.52, 1.06, -0.075), Color(0.36, 0.78, 0.70), PropFactory.mat(Color(0.36, 0.78, 0.70), 0.5, 0.3), node_name + "_PrinterDisplay")
	PropFactory.box(root, Vector3(0.14, 0.012, 0.20), pos + Vector3(0.52, 1.14, -0.04), Color(0.92, 0.92, 0.88), Vector3(-8, 0, 0), null, node_name + "_PrintedLabel")
	PropFactory.box(root, Vector3(0.20, 0.13, 0.12), pos + Vector3(0.12, 0.98, 0.14), Color(0.24, 0.28, 0.32), Vector3(0, -12, 0), null, node_name + "_Scanner")
	world._flat_box(root, Vector3(0.15, 0.035, 0.04), pos + Vector3(0.12, 1.02, 0.14), Color(0.90, 0.32, 0.24), PropFactory.mat(Color(0.90, 0.32, 0.24), 0.5, 0.3), node_name + "_ScannerLed", Vector3(0, -12, 0))
	PropFactory.box(root, Vector3(0.40, 0.30, 0.38), pos + Vector3(-0.30, 0.43, 0.0), Color(0.64, 0.52, 0.36), Vector3(0, 4, 0), null, node_name + "_ShelfParcel")

func _add_flower_cluster(root: Node3D, pos: Vector3, flower: Color, idx: int) -> void:
	for i in 2:
		var ox := -0.08 + float(i) * 0.16
		PropFactory.sphere(root, 0.075, pos + Vector3(ox, 0.02 + float(i % 2) * 0.03, 0.0), Color(0.28, 0.58, 0.34), Vector3(1.1, 0.85, 0.9), null, "DockFlowerLeaf_%d_%d" % [idx, i], 10, 6)
		PropFactory.sphere(root, 0.048, pos + Vector3(ox + 0.03, 0.10 + float(i % 2) * 0.035, 0.02), flower, Vector3.ONE, null, "DockFlower_%d_%d" % [idx, i], 8, 5)

func _add_delivery_sign(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	var metal := Color(0.30, 0.33, 0.37)
	var dark := Color(0.16, 0.20, 0.23)
	PropFactory.box(root, Vector3(0.30, 0.09, 0.28), pos + Vector3(0, 0.045, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, node_name + "_Base")
	PropFactory.cyl(root, 0.035, 0.045, 1.98, pos + Vector3(0, 1.06, 0), metal, Vector3.ZERO, null, 10, node_name + "_Pole")
	PropFactory.box(root, Vector3(0.76, 0.64, 0.08), pos + Vector3(0, 2.02, 0), accent, Vector3.ZERO, null, node_name + "_Panel")
	world._flat_box(root, Vector3(0.64, 0.52, 0.03), pos + Vector3(0, 2.02, -0.055), dark, null, node_name + "_Field")
	# Pictogramme colis + flèche de dépôt.
	PropFactory.box(root, Vector3(0.32, 0.24, 0.03), pos + Vector3(-0.09, 2.02, -0.075), Color(0.86, 0.72, 0.48), Vector3.ZERO, null, node_name + "_Box")
	world._flat_box(root, Vector3(0.32, 0.045, 0.035), pos + Vector3(-0.09, 2.02, -0.08), Color(0.70, 0.56, 0.36), null, node_name + "_BoxTape")
	world._flat_box(root, Vector3(0.10, 0.035, 0.035), pos + Vector3(0.24, 2.02, -0.075), Color(0.96, 0.96, 0.94), null, node_name + "_ArrowShaft")
	for i in 2:
		world._flat_box(root, Vector3(0.11, 0.035, 0.035), pos + Vector3(0.20, 2.02 + (0.045 if i == 0 else -0.045), -0.075), Color(0.96, 0.96, 0.94), null, "%s_ArrowHead_%d" % [node_name, i], Vector3(0, 0, 45.0 if i == 0 else -45.0))

func _add_info_totem(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	PropFactory.box(root, Vector3(0.34, 0.08, 0.28), pos + Vector3(0, 0.04, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, node_name + "_Base")
	PropFactory.box(root, Vector3(0.16, 1.16, 0.13), pos + Vector3(0, 0.66, 0), Color(0.26, 0.30, 0.34), Vector3.ZERO, null, node_name + "_Pole")
	PropFactory.box(root, Vector3(0.62, 0.76, 0.11), pos + Vector3(0, 1.54, 0), Color(0.16, 0.22, 0.26), Vector3.ZERO, null, node_name + "_Board")
	world._flat_box(root, Vector3(0.54, 0.10, 0.025), pos + Vector3(0, 1.80, -0.07), accent, null, node_name + "_Band")
	world._flat_box(root, Vector3(0.42, 0.06, 0.025), pos + Vector3(-0.04, 1.64, -0.072), Color(0.86, 0.90, 0.88), null, node_name + "_LineA")
	world._flat_box(root, Vector3(0.32, 0.05, 0.025), pos + Vector3(-0.09, 1.52, -0.072), Color(0.74, 0.82, 0.80), null, node_name + "_LineB")
	world._flat_box(root, Vector3(0.26, 0.05, 0.025), pos + Vector3(-0.12, 1.40, -0.072), Color(0.74, 0.82, 0.80), null, node_name + "_LineC")
	for i in 3:
		PropFactory.box(root, Vector3(0.10, 0.10, 0.025), pos + Vector3(-0.18 + float(i) * 0.18, 1.25, -0.072), [Color(0.26, 0.66, 0.44), Color(0.86, 0.66, 0.28), Color(0.28, 0.54, 0.74)][i], Vector3.ZERO, null, "%s_Icon_%d" % [node_name, i])

func _add_litter_bin(root: Node3D, pos: Vector3, body: Color, accent: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.18, 0.15, 0.62, pos + Vector3(0, 0.31, 0), body, Vector3.ZERO, null, 14, node_name + "_Body")
	PropFactory.cyl(root, 0.20, 0.20, 0.055, pos + Vector3(0, 0.64, 0), body.lightened(0.12), Vector3.ZERO, null, 14, node_name + "_Lid")
	PropFactory.cyl(root, 0.065, 0.065, 0.012, pos + Vector3(0, 0.67, 0), Color(0.10, 0.12, 0.14), Vector3.ZERO, null, 12, node_name + "_Opening")
	PropFactory.cyl(root, 0.186, 0.186, 0.045, pos + Vector3(0, 0.42, 0), accent, Vector3.ZERO, null, 14, node_name + "_Band")
	PropFactory.cyl(root, 0.21, 0.23, 0.05, pos + Vector3(0, 0.025, 0), Color(0.22, 0.24, 0.27), Vector3.ZERO, null, 14, node_name + "_Base")

func _add_loose_parcel(world, root: Node3D, pos: Vector3, accent: Color, yaw_deg: float, idx: int, node_name: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var c := Color(0.68, 0.56, 0.40) if idx == 0 else Color(0.62, 0.50, 0.36)
	PropFactory.box(holder, Vector3(0.44, 0.32, 0.36), Vector3(0, 0.16, 0), c, Vector3.ZERO, null, node_name + "_Carton")
	world._flat_box(holder, Vector3(0.46, 0.055, 0.38), Vector3(0, 0.165, 0), Color(0.86, 0.82, 0.70), null, node_name + "_Tape")
	world._flat_box(holder, Vector3(0.16, 0.10, 0.02), Vector3(0.08, 0.18, -0.185), accent, null, node_name + "_Sticker")
	world._flat_box(holder, Vector3(0.13, 0.065, 0.022), Vector3(0.08, 0.18, -0.187), Color(0.94, 0.94, 0.90), null, node_name + "_StickerLabel")
