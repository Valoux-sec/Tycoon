extends "res://scripts/rooms/room_module.gd"
## Réserve. Rayonnage sur le côté, cartons contre le mur et espace libre pour trois établis.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var trim: Color = look.get("trim", accent)
	var steel := Color(0.30, 0.34, 0.38)
	var safety := Color(0.94, 0.74, 0.26)
	# Bandeaux muraux et plinthe : peinture industrielle accordée au thème de la pièce.
	world._flat_box(root, Vector3(12.4, 0.10, 0.05), Vector3(0, 0.74, 3.69), trim.darkened(0.35), null, "StorageSafetyBand")
	world._flat_box(root, Vector3(12.4, 0.05, 0.055), Vector3(0, 0.83, 3.685), safety.darkened(0.18), null, "StorageSafetyStripe")
	world._flat_box(root, Vector3(12.4, 0.07, 0.06), Vector3(0, 0.17, 3.68), steel, null, "StorageBaseboard")
	world._make_storage_rack(root, Vector3(6.34, 0.12, -2.42), 90.0, trim, 2, 1.58, 0.50, 1.88)
	# Panneau d'inventaire mural entre le passage nord et les rayonnages.
	world._add_wall_panel(root, 1.72, 1.19, 1.05, 0.58, Color(0.91, 0.92, 0.89), trim.darkened(0.38), "StorageInventoryBoard", 3.66)
	world._flat_box(root, Vector3(0.86, 0.035, 0.025), Vector3(1.62, 1.35, 3.605), Color(0.22, 0.30, 0.38), null, "StorageBoardTitle")
	for i in 4:
		world._flat_box(root, Vector3(0.66 - float(i % 2) * 0.12, 0.028, 0.022), Vector3(1.62 - float(i % 2) * 0.06, 1.24 - float(i) * 0.075, 3.602), Color(0.38, 0.46, 0.52), null, "StorageBoardLine_%d" % i)
	for sx in [-0.38, 0.38]:
		world._flat_box(root, Vector3(0.035, 0.035, 0.035), Vector3(1.72 + float(sx), 1.44, 3.59), safety, null, "StorageBoardPin")
	world._flat_box(root, Vector3(1.25, 0.035, 0.06), Vector3(1.72, 1.56, 3.62), Color(0.94, 0.90, 0.78), PropFactory.mat(Color(0.94, 0.90, 0.78), 0.55, 0.35), "StorageBoardLight")

func build_decor(world, root: Node3D, _accent: Color) -> void:
	world._place_kenney_fit(root, "furniture", "cardboardBoxClosed", 0.82, 0.74, 0.78, 10.0, Vector3(-5.95, 0.12, 2.55))
	world._place_kenney_fit(root, "furniture", "cardboardBoxOpen", 0.62, 0.58, 0.46, -14.0, Vector3(-5.15, 0.12, 3.05))

func accent_light_positions() -> Array:
	return [Vector3(-4.5, 2.05, 2.55), Vector3(4.55, 2.05, 2.25), Vector3(5.0, 2.05, -2.35)]
