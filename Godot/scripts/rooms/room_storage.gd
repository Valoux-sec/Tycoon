extends "res://scripts/rooms/room_module.gd"
## Réserve : bandeau de sécurité, rayonnages fixes, allée peinte, zone de stockage
## hachurée, flèches vers la sortie, palettes, chariots et tableau d'inventaire.
## Les milieux de murs nord/sud (x ≈ 0) et est/ouest (z ≈ 0) restent libres pour
## les ouvertures de passage entre pièces.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var trim: Color = look.get("trim", accent)
	var floor_col: Color = look.get("floor", Color(0.28, 0.26, 0.22))
	var wall_col: Color = look.get("wall", Color(0.63, 0.58, 0.50))
	var steel := Color(0.30, 0.34, 0.38)
	var steel_light := Color(0.56, 0.60, 0.64)
	var safety := Color(0.94, 0.74, 0.26)
	# Bandeaux muraux et plinthe : peinture industrielle accordée au thème de la pièce.
	world._flat_box(root, Vector3(12.4, 0.10, 0.05), Vector3(0, 0.74, 3.69), trim.darkened(0.35), null, "StorageSafetyBand")
	world._flat_box(root, Vector3(12.4, 0.05, 0.055), Vector3(0, 0.83, 3.685), safety.darkened(0.18), null, "StorageSafetyStripe")
	world._flat_box(root, Vector3(12.4, 0.07, 0.06), Vector3(0, 0.17, 3.68), steel, null, "StorageBaseboard")
	for i in 6:
		world._flat_box(root, Vector3(0.52, 0.16, 0.045), Vector3(-5.15 + float(i) * 2.06, 0.74, 3.655), Color(0.16, 0.18, 0.21), null, "StorageBandHazard_%d" % i)
	# Rayonnages nord (existants) + rayonnages latéraux est, hors axe des passages.
	world._make_storage_rack(root, Vector3(3.40, 0.12, 3.52), 180.0, trim, 0)
	world._make_storage_rack(root, Vector3(5.30, 0.12, 3.52), 180.0, trim, 1)
	world._make_storage_rack(root, Vector3(6.34, 0.12, -2.42), 90.0, trim, 2, 1.58, 0.50, 1.88)
	# Panneau d'inventaire mural entre le passage nord et les rayonnages.
	world._add_wall_panel(root, 1.72, 1.19, 1.05, 0.58, Color(0.91, 0.92, 0.89), trim.darkened(0.38), "StorageInventoryBoard", 3.66)
	world._flat_box(root, Vector3(0.86, 0.035, 0.025), Vector3(1.62, 1.35, 3.605), Color(0.22, 0.30, 0.38), null, "StorageBoardTitle")
	for i in 4:
		world._flat_box(root, Vector3(0.66 - float(i % 2) * 0.12, 0.028, 0.022), Vector3(1.62 - float(i % 2) * 0.06, 1.24 - float(i) * 0.075, 3.602), Color(0.38, 0.46, 0.52), null, "StorageBoardLine_%d" % i)
	for sx in [-0.38, 0.38]:
		world._flat_box(root, Vector3(0.035, 0.035, 0.035), Vector3(1.72 + float(sx), 1.44, 3.59), safety, null, "StorageBoardPin")
	world._flat_box(root, Vector3(1.25, 0.035, 0.06), Vector3(1.72, 1.56, 3.62), Color(0.94, 0.90, 0.78), PropFactory.mat(Color(0.94, 0.90, 0.78), 0.55, 0.35), "StorageBoardLight")
	# Marquages au sol historiques conservés.
	for i in 6:
		world._floor_paint(root, 0.66, 0.10, -5.0 + float(i) * 1.05, -2.95, trim.darkened(0.12), "StorageLaneDash_%d" % i)
	world._floor_paint(root, 2.5, 0.08, 5.10, -3.35, trim.darkened(0.15), "StorageZoneN")
	world._floor_paint(root, 2.5, 0.08, 5.10, -1.65, trim.darkened(0.15), "StorageZoneS")
	world._floor_paint(root, 0.08, 1.70, 3.85, -2.50, trim.darkened(0.15), "StorageZoneW")
	world._floor_paint(root, 0.08, 1.70, 6.35, -2.50, trim.darkened(0.15), "StorageZoneE")
	for i in 3:
		world._floor_paint_rot(root, 1.6, 0.06, 4.45 + float(i) * 0.65, -2.50, trim.darkened(0.35), "StorageZoneHatch_%d" % i, 45.0)
	world._add_floor_chevrons(root, Vector3(-4.1, 0.0, -2.3), Vector3(-1.0, 0.0, 0.0), 3, trim, "StorageLinkX", 0.58, 0.124)
	world._add_floor_chevrons(root, Vector3(-5.85, 0.0, -0.6), Vector3(0.0, 0.0, -1.0), 3, trim, "StorageLinkZ", 0.58, 0.124)
	# Bande de sécurité discrète côté sud et liseré d'allée centrale.
	world._floor_paint(root, 5.6, 0.07, 2.65, -3.42, safety.darkened(0.22), "StorageSouthHazardLine")
	for i in 4:
		world._floor_paint_rot(root, 0.42, 0.055, 0.78 + float(i) * 1.22, -3.42, Color(0.14, 0.16, 0.19), "StorageSouthHazardTick_%d" % i, 32.0)
	# Potelets de protection devant les angles des rayonnages est.
	for rz in [-1.62, -3.20]:
		PropFactory.cyl(root, 0.055, 0.065, 0.62, Vector3(6.06, 0.43, float(rz)), safety.darkened(0.10), Vector3.ZERO, null, 10, "StorageBollard")
		PropFactory.cyl(root, 0.060, 0.060, 0.11, Vector3(6.06, 0.52, float(rz)), Color(0.15, 0.17, 0.20), Vector3.ZERO, null, 10, "StorageBollardBand")
	# Luminaires muraux : deux réglettes au-dessus des zones de travail.
	for lx in [-4.9, 4.92]:
		world._flat_box(root, Vector3(1.25, 0.055, 0.08), Vector3(float(lx), 1.56, 3.62), Color(0.92, 0.94, 0.92), PropFactory.mat(Color(1.0, 0.93, 0.78), 1.15, 0.35), "StorageWallLuminaire")
		world._flat_box(root, Vector3(1.38, 0.035, 0.10), Vector3(float(lx), 1.59, 3.64), steel, null, "StorageWallLuminaireHood")
	# Conduite électrique et boîte de jonction en hauteur, hors centre de passage.
	world._flat_box(root, Vector3(4.9, 0.035, 0.045), Vector3(-4.2, 1.60, 3.61), steel_light, null, "StorageConduit")
	PropFactory.box(root, Vector3(0.20, 0.18, 0.10), Vector3(-5.55, 1.48, 3.59), steel, Vector3.ZERO, null, "StorageJunctionBox")
	world._flat_box(root, Vector3(0.08, 0.08, 0.03), Vector3(-5.55, 1.50, 3.53), safety, null, "StorageJunctionMark")
	# Supersposition murale au-dessus de la zone de dépose (côté sud).
	for i in 3:
		world._flat_box(root, Vector3(0.92, 0.05, 0.04), Vector3(4.25 + float(i) * 0.55, 0.215, -3.72), wall_col.lightened(0.10) if i == 0 else floor_col.lightened(0.10), null, "StorageSouthSkirtPanel")

func build_decor(world, root: Node3D, accent: Color) -> void:
	var trim: Color = accent
	world._make_room_rug(root, Vector3(-1.7, 0, 0.9), 3.4, 1.8, accent.darkened(0.50), accent.lightened(0.18))
	world._place_kenney_fit(root, "furniture", "cardboardBoxClosed", 0.82, 0.74, 0.78, 10.0, Vector3(-5.95, 0.12, 2.55))
	world._place_kenney_fit(root, "furniture", "cardboardBoxOpen", 0.62, 0.58, 0.46, -14.0, Vector3(-5.15, 0.12, 3.05))
	# Palettes filmées et empilées : une au sud-ouest de l'allée, une en zone de dépose sud.
	_make_pallet_stack(world, root, Vector3(-2.65, 0.12, -2.72), 5.0, accent, 0, "StoragePalletWest")
	_make_pallet_stack(world, root, Vector3(3.08, 0.12, -2.72), -8.0, accent, 1, "StoragePalletDock")
	# Chariot cage mobile au coin sud-ouest, hors des axes de passage.
	_make_roll_cart(world, root, Vector3(-5.95, 0.12, -2.62), 4.0, accent, 0)
	# Petit chariot à bacs au nord-ouest, le long du mur.
	_make_bin_trolley(world, root, Vector3(-5.85, 0.12, 1.68), 90.0, accent)
	# Caisses et corbeilles de rangement au sud-est, hors passage est et hors zone de dépose.
	PropFactory.box(root, Vector3(0.64, 0.44, 0.48), Vector3(5.72, 0.36, -1.24), Color(0.34, 0.45, 0.52), Vector3(0, 6, 0), null, "StorageLooseBinA")
	PropFactory.box(root, Vector3(0.56, 0.36, 0.44), Vector3(4.94, 0.31, -1.28), Color(0.62, 0.52, 0.38), Vector3(0, -9, 0), null, "StorageLooseBinB")
	world._flat_box(root, Vector3(0.44, 0.04, 0.03), Vector3(5.72, 0.50, -1.475), accent.darkened(0.20), null, "StorageLooseBinLabel")
	# Poteau d'étiquetage à l'entrée de la zone de stockage est.
	PropFactory.cyl(root, 0.035, 0.04, 1.28, Vector3(3.65, 0.76, -1.38), Color(0.34, 0.38, 0.42), Vector3.ZERO, null, 8, "StorageZonePost")
	PropFactory.box(root, Vector3(0.46, 0.24, 0.035), Vector3(3.65, 1.29, -1.38), Color(0.88, 0.90, 0.90), Vector3.ZERO, null, "StorageZoneSign")
	world._flat_box(root, Vector3(0.34, 0.05, 0.025), Vector3(3.65, 1.33, -1.40), accent.darkened(0.18), null, "StorageZoneSignBand")
	world._flat_box(root, Vector3(0.26, 0.035, 0.025), Vector3(3.65, 1.24, -1.40), Color(0.28, 0.34, 0.40), null, "StorageZoneSignLine")
	# Détails muraux : panneau de consignes et extincteur près de la zone de dépose.
	world._add_wall_panel(root, -2.55, 1.15, 0.82, 0.66, Color(0.17, 0.21, 0.24), Color(0.86, 0.88, 0.88), "StorageSafetyBoard", 3.665)
	for i in 3:
		world._flat_box(root, Vector3(0.58 - float(i) * 0.08, 0.035, 0.025), Vector3(-2.55, 1.31 - float(i) * 0.11, 3.605), [Color(0.92, 0.72, 0.28), Color(0.82, 0.84, 0.82), Color(0.82, 0.84, 0.82)][i], null, "StorageSafetyBoardLine_%d" % i)
	PropFactory.cyl(root, 0.11, 0.11, 0.42, Vector3(-3.55, 0.94, 3.57), Color(0.78, 0.20, 0.18), Vector3.ZERO, null, 14, "StorageExtinguisher")
	PropFactory.cyl(root, 0.045, 0.055, 0.14, Vector3(-3.55, 1.20, 3.57), Color(0.18, 0.20, 0.22), Vector3.ZERO, null, 10, "StorageExtinguisherHead")
	PropFactory.box(root, Vector3(0.06, 0.30, 0.06), Vector3(-3.55, 1.53, 3.57), Color(0.22, 0.24, 0.27), Vector3.ZERO, null, "StorageExtinguisherBracket")
	# Trois bacs de pièces détachées colorés sur une desserte mobile sud-est.
	_make_parts_drawer(world, root, Vector3(2.32, 0.12, -0.95), 0.0, trim)

func accent_light_positions() -> Array:
	return [Vector3(-4.5, 2.05, 2.55), Vector3(4.55, 2.05, 2.25), Vector3(5.0, 2.05, -2.35)]

func _make_pallet_stack(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color, variant: int, prefix: String) -> void:
	var holder := Node3D.new()
	holder.name = prefix
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var wood := Color(0.60, 0.47, 0.32)
	var wood_dark := Color(0.46, 0.36, 0.25)
	var carton_a := Color(0.68, 0.55, 0.38)
	var carton_b := Color(0.61, 0.49, 0.34)
	var carton_c := Color(0.73, 0.61, 0.44)
	PropFactory.box(holder, Vector3(1.10, 0.07, 0.92), Vector3(0, 0.035, 0), wood_dark, Vector3.ZERO, null, "PalletBase")
	for sx in [-0.42, 0.0, 0.42]:
		PropFactory.box(holder, Vector3(0.10, 0.11, 0.90), Vector3(float(sx), 0.115, 0), wood, Vector3.ZERO, null, "PalletBeam")
	PropFactory.box(holder, Vector3(1.14, 0.04, 0.94), Vector3(0, 0.19, 0), wood, Vector3.ZERO, null, "PalletDeck")
	if variant == 0:
		PropFactory.box(holder, Vector3(0.82, 0.52, 0.72), Vector3(-0.06, 0.47, 0.0), carton_a, Vector3.ZERO, null, "PalletCartonA")
		PropFactory.box(holder, Vector3(0.46, 0.34, 0.46), Vector3(0.18, 0.90, -0.05), carton_b, Vector3(0, 9, 0), null, "PalletCartonB")
		PropFactory.box(holder, Vector3(0.34, 0.26, 0.36), Vector3(-0.24, 0.86, 0.10), carton_c, Vector3(0, -7, 0), null, "PalletCartonC")
		world._flat_box(holder, Vector3(0.86, 0.055, 0.74), Vector3(-0.06, 0.48, 0.0), Color(0.84, 0.80, 0.68), null, "PalletTapeA")
	else:
		PropFactory.box(holder, Vector3(0.54, 0.42, 0.70), Vector3(-0.22, 0.42, 0.0), carton_b, Vector3.ZERO, null, "PalletCartonA")
		PropFactory.box(holder, Vector3(0.48, 0.38, 0.68), Vector3(0.28, 0.40, 0.02), carton_a, Vector3(0, -5, 0), null, "PalletCartonB")
		PropFactory.box(holder, Vector3(0.40, 0.30, 0.42), Vector3(0.02, 0.75, -0.03), carton_c, Vector3(0, 8, 0), null, "PalletCartonC")
		PropFactory.box(holder, Vector3(0.26, 0.20, 0.30), Vector3(-0.20, 0.72, 0.08), carton_c.darkened(0.06), Vector3(0, -12, 0), null, "PalletCartonD")
		world._flat_box(holder, Vector3(1.0, 0.035, 0.06), Vector3(0.0, 0.235, -0.47), accent.darkened(0.15), null, "PalletStrapLow")
		world._flat_box(holder, Vector3(0.035, 0.035, 0.72), Vector3(0.04, 0.44, 0.0), Color(0.16, 0.18, 0.20), null, "PalletStrapMid")
		world._flat_box(holder, Vector3(0.32, 0.20, 0.02), Vector3(0.34, 0.42, -0.34), Color(0.90, 0.88, 0.80), null, "PalletLabelB")
	PropFactory.box(holder, Vector3(0.28, 0.16, 0.02), Vector3(-0.22, 0.52, -0.365), Color(0.90, 0.88, 0.80), Vector3.ZERO, null, "PalletLabelA")
	world._flat_box(holder, Vector3(0.16, 0.035, 0.024), Vector3(-0.22, 0.54, -0.378), accent.darkened(0.15), null, "PalletLabelBarA")
	world._flat_box(holder, Vector3(0.12, 0.035, 0.024), Vector3(-0.22, 0.48, -0.378), Color(0.26, 0.32, 0.38), null, "PalletLabelBarB")

func _make_roll_cart(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color, idx: int) -> void:
	var holder := Node3D.new()
	holder.name = "StorageRollCart_%d" % idx
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var steel := Color(0.34, 0.38, 0.43)
	var steel_light := Color(0.58, 0.62, 0.66)
	var shelf := Color(0.66, 0.69, 0.70)
	PropFactory.box(holder, Vector3(1.02, 0.06, 0.56), Vector3(0, 0.27, 0), shelf, Vector3.ZERO, null, "RollCartDeck")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.cyl(holder, 0.075, 0.075, 0.055, Vector3(float(sx) * 0.40, 0.075, float(sz) * 0.21), Color(0.12, 0.13, 0.15), Vector3(90, 0, 0), null, 12, "RollCartWheel")
			PropFactory.box(holder, Vector3(0.055, 0.88, 0.055), Vector3(float(sx) * 0.46, 0.72, float(sz) * 0.23), steel, Vector3.ZERO, null, "RollCartPost")
	PropFactory.box(holder, Vector3(0.98, 0.045, 0.52), Vector3(0, 1.03, 0), shelf.lightened(0.08), Vector3.ZERO, null, "RollCartTopShelf")
	PropFactory.box(holder, Vector3(0.92, 0.035, 0.06), Vector3(-0.56, 1.18, -0.22), steel_light, Vector3.ZERO, null, "RollCartHandleSide")
	PropFactory.box(holder, Vector3(0.92, 0.035, 0.06), Vector3(-0.56, 1.18, 0.22), steel_light, Vector3.ZERO, null, "RollCartHandleSide")
	PropFactory.box(holder, Vector3(0.06, 0.045, 0.50), Vector3(-0.56, 1.18, 0), steel_light, Vector3.ZERO, null, "RollCartHandleBar")
	for sx in [-0.46, 0.46]:
		for sz in [-0.23, 0.23]:
			PropFactory.box(holder, Vector3(0.055, 0.18, 0.055), Vector3(float(sx), 1.10, float(sz)), steel, Vector3.ZERO, null, "RollCartHandleRiser")
	PropFactory.box(holder, Vector3(0.36, 0.32, 0.42), Vector3(-0.26, 0.47, 0), Color(0.34, 0.45, 0.52), Vector3.ZERO, null, "RollCartBinA")
	PropFactory.box(holder, Vector3(0.34, 0.26, 0.40), Vector3(0.22, 0.44, 0.0), Color(0.64, 0.53, 0.38), Vector3(0, 4, 0), null, "RollCartBoxA")
	PropFactory.box(holder, Vector3(0.36, 0.28, 0.40), Vector3(-0.25, 0.80, 0), Color(0.62, 0.51, 0.37), Vector3.ZERO, null, "RollCartBoxB")
	PropFactory.box(holder, Vector3(0.36, 0.24, 0.42), Vector3(0.24, 0.78, 0.0), Color(0.34, 0.46, 0.54).lightened(0.05), Vector3(0, -3, 0), null, "RollCartBinB")
	PropFactory.box(holder, Vector3(0.32, 0.20, 0.36), Vector3(0.0, 1.165, 0.0), Color(0.68, 0.56, 0.40), Vector3(0, 6, 0), null, "RollCartBoxC")
	world._flat_box(holder, Vector3(0.86, 0.035, 0.045), Vector3(0, 0.31, -0.295), accent.darkened(0.15), null, "RollCartDeckStripe")

func _make_bin_trolley(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color) -> void:
	var holder := Node3D.new()
	holder.name = "StorageBinTrolley"
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var steel := Color(0.36, 0.40, 0.44)
	PropFactory.box(holder, Vector3(0.92, 0.05, 0.48), Vector3(0, 0.30, 0), Color(0.62, 0.65, 0.67), Vector3.ZERO, null, "BinTrolleyDeck")
	for sx in [-0.36, 0.36]:
		for sz in [-0.18, 0.18]:
			PropFactory.cyl(holder, 0.06, 0.06, 0.045, Vector3(float(sx), 0.075, float(sz)), Color(0.13, 0.14, 0.16), Vector3(90, 0, 0), null, 10, "BinTrolleyWheel")
	PropFactory.box(holder, Vector3(0.86, 0.70, 0.04), Vector3(0, 0.70, -0.22), steel, Vector3.ZERO, null, "BinTrolleyBack")
	for sx in [-0.42, 0.42]:
		PropFactory.box(holder, Vector3(0.045, 0.92, 0.045), Vector3(float(sx), 0.76, -0.20), steel, Vector3.ZERO, null, "BinTrolleyUpright")
	PropFactory.box(holder, Vector3(0.045, 0.045, 0.46), Vector3(-0.42, 1.20, 0.0), steel, Vector3.ZERO, null, "BinTrolleyHandle")
	PropFactory.box(holder, Vector3(0.045, 0.045, 0.46), Vector3(0.42, 1.20, 0.0), steel, Vector3.ZERO, null, "BinTrolleyHandle")
	PropFactory.box(holder, Vector3(0.86, 0.045, 0.045), Vector3(0, 1.20, 0.22), steel, Vector3.ZERO, null, "BinTrolleyHandleBar")
	var bin_cols := [Color(0.33, 0.45, 0.53), Color(0.62, 0.52, 0.38), accent.darkened(0.18)]
	for i in 3:
		var bx := -0.28 + float(i) * 0.28
		PropFactory.box(holder, Vector3(0.24, 0.42, 0.34), Vector3(bx, 0.545, -0.02), bin_cols[i], Vector3.ZERO, null, "BinTrolleyBin_%d" % i)
		world._flat_box(holder, Vector3(0.20, 0.03, 0.025), Vector3(bx, 0.66, -0.195), bin_cols[i].lightened(0.22), null, "BinTrolleyBinLabel_%d" % i)

func _make_parts_drawer(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color) -> void:
	var holder := Node3D.new()
	holder.name = "StoragePartsDrawer"
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var body := Color(0.36, 0.40, 0.45)
	var steel := Color(0.62, 0.66, 0.68)
	PropFactory.box(holder, Vector3(0.86, 0.70, 0.48), Vector3(0, 0.47, 0), body, Vector3.ZERO, null, "PartsDrawerBody")
	PropFactory.box(holder, Vector3(0.92, 0.05, 0.54), Vector3(0, 0.84, 0), steel, Vector3.ZERO, null, "PartsDrawerTop")
	for sx in [-0.34, 0.34]:
		PropFactory.cyl(holder, 0.065, 0.065, 0.05, Vector3(float(sx), 0.075, -0.16), Color(0.12, 0.13, 0.15), Vector3(90, 0, 0), null, 10, "PartsDrawerWheel")
		PropFactory.cyl(holder, 0.065, 0.065, 0.05, Vector3(float(sx), 0.075, 0.16), Color(0.12, 0.13, 0.15), Vector3(90, 0, 0), null, 10, "PartsDrawerWheel")
	for row in 3:
		for col in 3:
			var dx := -0.26 + float(col) * 0.26
			var dy := 0.24 + float(row) * 0.19
			var dcol: Color = [accent.darkened(0.10), Color(0.62, 0.54, 0.42), Color(0.46, 0.54, 0.58)][row]
			PropFactory.box(holder, Vector3(0.22, 0.15, 0.03), Vector3(dx, dy, -0.255), dcol, Vector3.ZERO, null, "PartsDrawerFront")
			world._flat_box(holder, Vector3(0.12, 0.022, 0.025), Vector3(dx, dy + 0.025, -0.276), steel.lightened(0.15), null, "PartsDrawerHandle")
	world._flat_box(holder, Vector3(0.70, 0.03, 0.02), Vector3(0, 0.80, -0.255), accent.darkened(0.25), null, "PartsDrawerTrim")
	# Deux bacs ouverts sur le dessus.
	PropFactory.box(holder, Vector3(0.30, 0.16, 0.34), Vector3(-0.20, 0.95, 0.0), Color(0.34, 0.46, 0.54), Vector3.ZERO, null, "PartsTopBinA")
	PropFactory.box(holder, Vector3(0.28, 0.13, 0.32), Vector3(0.20, 0.935, 0.02), Color(0.66, 0.55, 0.40), Vector3(0, -5, 0), null, "PartsTopBinB")
