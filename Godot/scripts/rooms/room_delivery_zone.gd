extends "res://scripts/rooms/room_module.gd"
## Zone de livraison : quai surélevé, porte sectionnelle, signalétique jaune/noir,
## palettes et colis procéduraux, liaison peinte vers la réserve (coin nord-est).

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
	# Palettes, colis et cônes.
	_make_delivery_pallet(world, root, Vector3(2.15, 0.11, -1.25), 8.0, 0, "DockPalletA")
	_make_delivery_pallet(world, root, Vector3(4.35, 0.11, -2.15), -12.0, 1, "DockPalletB")
	for i in 3:
		_add_dock_cone(world, root, Vector3(-0.6 + float(i) * 1.25, 0.11, 1.95), accent, i)
	# Liaison peinte : +X puis +Z vers le coin nord-est, qui touche la réserve.
	world._add_floor_chevrons(root, Vector3(2.35, 0.0, 0.45), Vector3(1.0, 0.0, 0.0), 4, accent, "DockLinkX", 0.62, 0.124)
	world._add_floor_chevrons(root, Vector3(5.75, 0.0, 0.95), Vector3(0.0, 0.0, 1.0), 4, accent, "DockLinkZ", 0.58, 0.124)
	# Zone de dépose et rive sud.
	world._flat_box(root, Vector3(2.6, 0.010, 0.10), Vector3(2.15, 0.118, -2.35), white, null, "DockZoneEdgeN")
	world._flat_box(root, Vector3(2.6, 0.010, 0.10), Vector3(2.15, 0.118, -0.35), white, null, "DockZoneEdgeS")
	world._flat_box(root, Vector3(0.10, 0.010, 2.0), Vector3(0.85, 0.118, -1.35), white, null, "DockZoneEdgeW")
	world._flat_box(root, Vector3(0.10, 0.010, 2.0), Vector3(3.45, 0.118, -1.35), white, null, "DockZoneEdgeE")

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
		PropFactory.box(holder, Vector3(0.34, 0.26, 0.40), Vector3(0.02, 0.745, -0.02), c0, Vector3(0, 8, 0), null, "PalletCartonC")

func _add_dock_cone(world, root: Node3D, pos: Vector3, color: Color, idx: int) -> void:
	PropFactory.box(root, Vector3(0.34, 0.04, 0.34), pos + Vector3(0, 0.02, 0), Color(0.16, 0.17, 0.19), Vector3.ZERO, null, "DockConeBase_%d" % idx)
	PropFactory.cyl(root, 0.05, 0.14, 0.48, pos + Vector3(0, 0.28, 0), color, Vector3.ZERO, null, 10, "DockCone_%d" % idx)
	PropFactory.cyl(root, 0.095, 0.11, 0.07, pos + Vector3(0, 0.28, 0), Color(0.92, 0.93, 0.93), Vector3.ZERO, null, 10, "DockConeBand_%d" % idx)
