extends "res://scripts/world_base.gd"
## Coque de la boutique, enseigne, caisse et éléments muraux.

const WORLD_ANIMATIONS := preload("res://scripts/world_animations.gd")
# Centre de l'enseigne au mur du fond (sculpta/map_shop.sculta).
const SHOP_SIGN_CENTER := Vector3(-3.55, 2.77, 3.76)
const SIDEWALK_TOP := 0.045
const SIDEWALK_COL := Color(0.68, 0.71, 0.71)
const SIDEWALK_ALT := Color(0.63, 0.66, 0.67)
const SIDEWALK_JOINT := Color(0.42, 0.46, 0.49)
const SIDEWALK_CURB := Color(0.80, 0.82, 0.81)

## Végétation extérieure : un MultiMeshInstance3D par modèle Kenney et par politique d'ombre.
var _nature_cache: Dictionary = {}
var _nature_groups: Dictionary = {}

func _build_shop_shell() -> void:
	var shell := SC.raw("map_shop")
	if shell != null:
		_build_shop_shell_sculpted(shell)
		return
	PropFactory.box(self, Vector3(14.0, 0.10, 8.0), Vector3(0, -0.055, 0), Color(0.12, 0.17, 0.25))
	var tile_a := PropFactory.mat(Color(0.31, 0.41, 0.54), 0.0, 0.42)
	var tile_b := PropFactory.mat(Color(0.39, 0.50, 0.64), 0.0, 0.42)
	for ix in 14:
		for iz in 8:
			var c := Color(0.31, 0.41, 0.54) if (ix + iz) % 2 == 0 else Color(0.39, 0.50, 0.64)
			PropFactory.box(self, Vector3(0.958, 0.11, 0.958), Vector3(-6.5 + ix, -0.055, -3.5 + iz), c, Vector3.ZERO, tile_a if (ix + iz) % 2 == 0 else tile_b)
	# Liseré de sol
	PropFactory.box(self, Vector3(14.1, 0.035, 0.16), Vector3(0, 0.015, -3.94), COL_ACCENT.darkened(0.35))
	PropFactory.box(self, Vector3(14.1, 0.035, 0.16), Vector3(0, 0.015, 3.94), COL_ACCENT.darkened(0.35))
	PropFactory.box(self, Vector3(0.16, 0.035, 7.9), Vector3(-6.94, 0.015, 0), COL_ACCENT.darkened(0.35))
	PropFactory.box(self, Vector3(0.16, 0.035, 7.9), Vector3(6.94, 0.015, 0), COL_ACCENT.darkened(0.35))
	# Murs nord et ouest (hauts), murs est et sud (bas, coupe isométrique)
	PropFactory.box(self, Vector3(14.5, 2.85, 0.28), Vector3(0, 1.425, 4.02), COL_WALL)
	PropFactory.box(self, Vector3(14.5, 0.30, 0.30), Vector3(0, 0.30, 4.01), COL_WALL_DARK)
	PropFactory.box(self, Vector3(14.6, 0.14, 0.36), Vector3(0, 2.86, 4.02), COL_TRIM)
	PropFactory.box(self, Vector3(0.28, 2.85, 8.4), Vector3(-7.02, 1.425, 0), COL_WALL)
	PropFactory.box(self, Vector3(0.30, 0.30, 8.4), Vector3(-7.01, 0.30, 0), COL_WALL_DARK)
	PropFactory.box(self, Vector3(0.36, 0.14, 8.5), Vector3(-7.02, 2.86, 0), COL_TRIM)
	PropFactory.box(self, Vector3(0.24, 0.85, 8.2), Vector3(7.02, 0.425, 0), COL_WALL)
	PropFactory.box(self, Vector3(0.32, 0.12, 8.25), Vector3(7.02, 0.87, 0), COL_TRIM)
	PropFactory.box(self, Vector3(5.35, 0.40, 0.24), Vector3(-4.25, 0.20, -4.02), COL_WALL)
	PropFactory.box(self, Vector3(5.35, 0.40, 0.24), Vector3(4.25, 0.20, -4.02), COL_WALL)
	PropFactory.box(self, Vector3(5.4, 0.14, 0.32), Vector3(-4.25, 0.44, -4.02), COL_TRIM)
	PropFactory.box(self, Vector3(5.4, 0.14, 0.32), Vector3(4.25, 0.44, -4.02), COL_TRIM)
	# Façade en coupe et enseigne au fond, comme sur le modèle Sculta.
	for sx in [-1.48, 1.48]:
		PropFactory.box(self, Vector3(0.26, 0.74, 0.32), Vector3(sx, 0.37, -4.04), COL_NAVY)
		PropFactory.box(self, Vector3(0.34, 0.075, 0.42), Vector3(sx, 0.78, -4.04), COL_GOLD, Vector3.ZERO, PropFactory.mat(COL_GOLD, 0.9))
	PropFactory.box(self, Vector3(2.65, 0.06, 0.44), Vector3(0, 0.03, -4.1), COL_DARK_METAL)
	var sign_root := Node3D.new()
	sign_root.name = "ShopSign"
	sign_root.position = SHOP_SIGN_CENTER
	add_child(sign_root)
	PropFactory.box(sign_root, Vector3(4.72, 1.02, 0.18), Vector3(0, 0, 0.03), COL_TRIM)
	PropFactory.box(sign_root, Vector3(4.48, 0.80, 0.10), Vector3(0, 0, -0.11), COL_NAVY)
	PropFactory.box(sign_root, Vector3(4.48, 0.075, 0.06), Vector3(0, -0.365, -0.19), COL_ORANGE)
	for sx in [-1.0, 1.0]:
		PropFactory.box(sign_root, Vector3(1.40, 0.065, 0.03), Vector3(sx * 1.20, 0.08, -0.175), COL_CYAN, Vector3.ZERO, PropFactory.mat(COL_CYAN, 1.3))
	PropFactory.box(sign_root, Vector3(0.18, 0.58, 0.03), Vector3(0, 0.02, -0.175), COL_GOLD, Vector3(0, 0, -26), PropFactory.mat(COL_GOLD, 1.3))
	# Comptoir d'accueil
	PropFactory.box(self, Vector3(3.2, 1.0, 0.62), Vector3(0, 0.50, -2.35), Color(0.20, 0.30, 0.42))
	PropFactory.box(self, Vector3(3.36, 0.10, 0.78), Vector3(0, 1.03, -2.35), Color(0.78, 0.60, 0.38))
	PropFactory.box(self, Vector3(3.0, 0.16, 0.04), Vector3(0, 0.78, -2.68), COL_ACCENT, Vector3.ZERO, PropFactory.mat(COL_ACCENT, 0.5))
	PropFactory.box(self, Vector3(0.06, 0.70, 0.66), Vector3(-1.60, 0.50, -2.35), Color(0.16, 0.24, 0.34))
	PropFactory.box(self, Vector3(0.06, 0.70, 0.66), Vector3(1.60, 0.50, -2.35), Color(0.16, 0.24, 0.34))
	# Caisse / écran sur le comptoir
	PropFactory.cyl(self, 0.08, 0.12, 0.12, Vector3(0.95, 1.14, -2.25), COL_DARK_METAL, Vector3.ZERO, null, 12)
	PropFactory.box(self, Vector3(0.46, 0.32, 0.06), Vector3(0.95, 1.35, -2.22), Color(0.08, 0.10, 0.13), Vector3(-8, -12, 0))
	PropFactory.box(self, Vector3(0.40, 0.26, 0.015), Vector3(0.95, 1.355, -2.255), COL_CYAN, Vector3(-8, -12, 0), PropFactory.mat(COL_CYAN, 0.9))
	PropFactory.box(self, Vector3(0.18, 0.08, 0.24), Vector3(1.22, 1.12, -2.12), Color(0.12, 0.14, 0.18), Vector3(0, 20, 0))
	PropFactory.box(self, Vector3(0.34, 0.04, 0.5), Vector3(-0.95, 1.10, -2.32), Color(0.2, 0.23, 0.28))
	# Plantes d'intérieur (feuillage généreux en couches, pot céramique)
	_add_shop_plants()
	# Tapis de file d'attente à l'entrée (bleu nuit, liserés cyan et orange)
	PropFactory.box(self, Vector3(3.2, 0.012, 0.92), Vector3(0, 0.006, -3.44), COL_NAVY)
	PropFactory.box(self, Vector3(2.8, 0.010, 0.60), Vector3(0, 0.012, -3.44), COL_NAVY.lightened(0.12))
	PropFactory.box(self, Vector3(2.8, 0.010, 0.07), Vector3(0, 0.013, -3.72), COL_ORANGE)
	PropFactory.box(self, Vector3(2.8, 0.010, 0.07), Vector3(0, 0.013, -3.16), COL_ACCENT)
	# Tapis rond de la zone d'attente (liseré cyan, médaillon doré)
	PropFactory.cyl(self, 2.12, 2.12, 0.012, Vector3(-2.45, 0.008, 1.05), Color(0.10, 0.17, 0.30), Vector3.ZERO, null, 40)
	PropFactory.cyl(self, 1.90, 1.90, 0.014, Vector3(-2.45, 0.010, 1.05), Color(0.16, 0.27, 0.44), Vector3.ZERO, null, 40)
	PropFactory.cyl(self, 1.82, 1.82, 0.015, Vector3(-2.45, 0.011, 1.05), Color(0.13, 0.22, 0.38), Vector3.ZERO, null, 40)
	for ring_r in [1.66, 0.72]:
		PropFactory.cyl(self, ring_r + 0.045, ring_r + 0.045, 0.017, Vector3(-2.45, 0.012, 1.05), COL_ACCENT.darkened(0.15), Vector3.ZERO, null, 36)
		PropFactory.cyl(self, ring_r, ring_r, 0.018, Vector3(-2.45, 0.013, 1.05), Color(0.13, 0.22, 0.38), Vector3.ZERO, null, 36)
	PropFactory.cyl(self, 0.26, 0.26, 0.019, Vector3(-2.45, 0.014, 1.05), COL_GOLD.darkened(0.1), Vector3.ZERO, null, 24)
	# Fontaine à eau et corbeille dans le coin sud-est
	var cooler := Node3D.new()
	cooler.name = "WaterCooler"
	cooler.position = Vector3(6.35, 0.0, -3.35)
	add_child(cooler)
	PropFactory.box(cooler, Vector3(0.44, 0.95, 0.42), Vector3(0, 0.475, 0), Color(0.82, 0.86, 0.90))
	PropFactory.box(cooler, Vector3(0.36, 0.10, 0.30), Vector3(0, 0.98, 0), Color(0.20, 0.26, 0.34))
	PropFactory.cyl(cooler, 0.15, 0.15, 0.46, Vector3(0, 1.30, 0), Color(0.38, 0.78, 0.95), Vector3.ZERO, PropFactory.mat(Color(0.38, 0.78, 0.95), 0.08), 14)
	PropFactory.box(cooler, Vector3(0.11, 0.06, 0.04), Vector3(0, 0.78, -0.23), Color(0.20, 0.24, 0.30))
	PropFactory.cyl(self, 0.19, 0.15, 0.48, Vector3(5.72, 0.24, -3.48), Color(0.18, 0.34, 0.44), Vector3.ZERO, null, 12)
	PropFactory.cyl(self, 0.21, 0.21, 0.05, Vector3(5.72, 0.50, -3.48), Color(0.12, 0.22, 0.30), Vector3.ZERO, null, 12)
	# Mur d'outils : panneau perforé + deux racks d'outils procéduraux originaux (atelier de précision)
	PropFactory.box(self, Vector3(4.45, 1.66, 0.08), Vector3(2.65, 1.87, 3.86), Color(0.15, 0.20, 0.27))
	PropFactory.box(self, Vector3(4.55, 0.09, 0.12), Vector3(2.65, 2.74, 3.84), COL_TRIM.darkened(0.15))
	PropFactory.box(self, Vector3(4.55, 0.07, 0.12), Vector3(2.65, 1.00, 3.84), COL_TRIM.darkened(0.22))
	for i in 11:
		PropFactory.cyl(self, 0.018, 0.018, 0.025, Vector3(0.65 + i * 0.40, 1.06, 3.82), Color(0.45, 0.5, 0.56), Vector3(90, 0, 0), null, 8)
	for i in 11:
		PropFactory.cyl(self, 0.018, 0.018, 0.025, Vector3(0.65 + i * 0.40, 2.68, 3.82), Color(0.45, 0.5, 0.56), Vector3(90, 0, 0), null, 8)
	_add_tool_wall_rack(Vector3(1.62, 1.10, 3.77), 0, "WallToolRackPrecision")
	_add_tool_wall_rack(Vector3(3.68, 1.10, 3.77), 1, "WallToolRackPower")
	# Distributeur automatique (coin nord-est) : Sculta puis procédural original
	_add_shop_vending()
	# Cadres muraux procéduraux originaux au-dessus des sièges (mur nord)
	_add_wall_picture(Vector3(-3.98, 1.68, 3.80), 1.24, 0.76, "skyline", "WallArt_Skyline")
	_add_wall_picture(Vector3(-2.58, 1.68, 3.80), 0.72, 0.74, "blueprint", "WallArt_Blueprint")
	_add_wall_picture(Vector3(-1.50, 1.68, 3.80), 0.58, 0.70, "maintenance", "WallArt_Maintenance")
	# Fenêtres procédurales originales sur le mur ouest (au-dessus des fauteuils)
	_add_wall_window(Vector3(-6.83, 1.58, 1.30), 1.16, 1.10, 0, "WallWindow_North")
	_add_wall_window(Vector3(-6.83, 1.58, -1.20), 1.16, 1.10, 1, "WallWindow_South")
	# Horloge murale
	PropFactory.cyl(self, 0.30, 0.30, 0.07, Vector3(-0.25, 2.35, 3.86), Color(0.13, 0.16, 0.2), Vector3(90, 0, 0), null, 20)
	PropFactory.cyl(self, 0.25, 0.25, 0.08, Vector3(-0.25, 2.35, 3.84), Color(0.9, 0.92, 0.94), Vector3(90, 0, 0), null, 20)
	PropFactory.box(self, Vector3(0.035, 0.18, 0.03), Vector3(-0.25, 2.42, 3.79), Color(0.1, 0.12, 0.14))
	PropFactory.box(self, Vector3(0.14, 0.035, 0.03), Vector3(-0.18, 2.35, 3.79), Color(0.1, 0.12, 0.14))
	_build_shop_lighting()

func _build_shop_shell_sculpted(shell: Node3D) -> void:
	## Coque de boutique generee avec Sculta (sculpta/map_shop.sculta) : sol damier, murs,
	## entrée en coupe, enseigne murale, comptoir, caisse, tapis, mur d'outils,
	## horloge, cadres et fenetres. Aucun texte 3D : les informations utiles sont en HUD 2D.
	shell.name = "ShopShell"
	add_child(shell)
	# Plantes d'intérieur (Sculta)
	_add_shop_plants()
	# Fontaine à eau (Sculta) et corbeille dans le coin sud-est
	var cooler := SC.fitted("water_cooler", 0.0, 0.0, 1.54, 180.0)
	if cooler != null:
		cooler.position = Vector3(6.35, 0.0, -3.35)
		add_child(cooler)
	else:
		var cooler_fb := Node3D.new()
		cooler_fb.name = "WaterCooler"
		cooler_fb.position = Vector3(6.35, 0.0, -3.35)
		add_child(cooler_fb)
		PropFactory.box(cooler_fb, Vector3(0.44, 0.95, 0.42), Vector3(0, 0.475, 0), Color(0.82, 0.86, 0.90))
		PropFactory.box(cooler_fb, Vector3(0.36, 0.10, 0.30), Vector3(0, 0.98, 0), Color(0.20, 0.26, 0.34))
		PropFactory.cyl(cooler_fb, 0.15, 0.15, 0.46, Vector3(0, 1.30, 0), Color(0.38, 0.78, 0.95), Vector3.ZERO, PropFactory.mat(Color(0.38, 0.78, 0.95), 0.08), 14)
	PropFactory.cyl(self, 0.19, 0.15, 0.48, Vector3(5.72, 0.24, -3.48), Color(0.18, 0.34, 0.44), Vector3.ZERO, null, 12)
	PropFactory.cyl(self, 0.21, 0.21, 0.05, Vector3(5.72, 0.50, -3.48), Color(0.12, 0.22, 0.30), Vector3.ZERO, null, 12)
	# Racks d'outils procéduraux originaux sur le panneau
	_add_tool_wall_rack(Vector3(1.62, 1.10, 3.70), 0, "WallToolRackPrecision")
	_add_tool_wall_rack(Vector3(3.68, 1.10, 3.70), 1, "WallToolRackPower")
	# Distributeur automatique (Sculta) dans le coin nord-est, repli procédural original
	_add_shop_vending()
	_build_shop_lighting()

func _add_shop_plants() -> void:
	## Trois plantes en pot de la boutique, communes à la coque Sculta et au repli procédural.
	for p in [Vector3(-6.35, 0.0, 3.32), Vector3(-6.3, 0.0, -3.35)]:
		var plant := _make_potted_plant(Color(0.24, 0.62, 0.34), 1.05, absi(int(p.z * 10.0)) % 2)
		plant.position = p
		add_child(plant)
	var corner_plant := _make_potted_plant(Color(0.28, 0.68, 0.38), 0.95, 1)
	corner_plant.position = Vector3(6.6, 0.0, 3.42)
	add_child(corner_plant)

func _add_shop_vending() -> void:
	## Distributeur automatique : modèle Sculta, repli procédural original si le GLB manque.
	var vending := SC.fitted("vending_machine", 0.0, 0.0, 2.12, 180.0)
	if vending != null:
		vending.name = "VendingMachine"
		vending.position = Vector3(5.52, 0.0, 3.36)
		add_child(vending)
	else:
		_add_wall_vending(Vector3(5.52, 0.0, 3.50))

func _build_shop_lighting() -> void:
	interior_light = OmniLight3D.new()
	interior_light.position = Vector3(0.0, 3.3, 0.6)
	interior_light.light_color = Color(1.0, 0.90, 0.76)
	interior_light.light_energy = 0.55
	interior_light.omni_range = 9.0
	interior_light.omni_attenuation = 0.65
	interior_light.light_specular = 0.30
	interior_light.shadow_enabled = false
	add_child(interior_light)

func _add_tool_wall_rack(pos: Vector3, variant: int, node_name: String) -> Node3D:
	## Rack d'outils mural original (procédural) : cadre acier, panneau et outils variés.
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	add_child(root)
	var w := 1.90
	var h := 1.54
	var metal := Color(0.20, 0.24, 0.30)
	var metal_light := Color(0.45, 0.50, 0.57)
	var board := Color(0.15, 0.20, 0.27)
	PropFactory.box(root, Vector3(w - 0.10, h - 0.10, 0.035), Vector3(0, h * 0.5, 0.03), board, Vector3.ZERO, null, "ToolRackBoard")
	for sx in [-1.0, 1.0]:
		PropFactory.box(root, Vector3(0.065, h, 0.085), Vector3(float(sx) * (w * 0.5 - 0.03), h * 0.5, 0.0), metal, Vector3.ZERO, null, "ToolRackPost")
	PropFactory.box(root, Vector3(w, 0.075, 0.09), Vector3(0, h - 0.035, 0.0), metal, Vector3.ZERO, null, "ToolRackTop")
	PropFactory.box(root, Vector3(w - 0.08, 0.045, 0.13), Vector3(0, 0.22, -0.03), metal_light, Vector3.ZERO, null, "ToolRackShelf")
	PropFactory.box(root, Vector3(w - 0.08, 0.03, 0.10), Vector3(0, 0.022, 0.0), metal, Vector3.ZERO, null, "ToolRackShelfLow")
	for i in 6:
		PropFactory.cyl(root, 0.012, 0.012, 0.02, Vector3(-w * 0.5 + 0.22 + float(i) * 0.29, h - 0.16, -0.001), Color(0.30, 0.36, 0.43), Vector3(90, 0, 0), null, 8, "ToolRackPeg")
	var bin_cols: Array[Color] = [Color(0.30, 0.45, 0.56), Color(0.56, 0.48, 0.38), Color(0.38, 0.50, 0.44)]
	if variant == 0:
		# Outils de précision : tournevis, clés, multimètre, fer à souder, bobines.
		var handle_cols: Array[Color] = [Color(0.92, 0.72, 0.25), Color(0.82, 0.30, 0.26), Color(0.30, 0.72, 0.88), Color(0.37, 0.80, 0.55)]
		for i in 4:
			var x := -0.72 + float(i) * 0.17
			PropFactory.box(root, Vector3(0.045, 0.24, 0.045), Vector3(x, 1.24, 0.0), handle_cols[i], Vector3.ZERO, null, "ScrewdriverHandle")
			PropFactory.box(root, Vector3(0.018, 0.20, 0.018), Vector3(x, 1.02, 0.0), metal_light, Vector3.ZERO, null, "ScrewdriverShaft")
		for i in 2:
			var x := -0.08 + float(i) * 0.18
			PropFactory.box(root, Vector3(0.042, 0.34, 0.028), Vector3(x, 1.19, 0.0), metal_light, Vector3(0, 0, 6.0 if i == 0 else -6.0), null, "Wrench")
			PropFactory.box(root, Vector3(0.11, 0.07, 0.035), Vector3(x, 1.37, 0.0), metal, Vector3.ZERO, null, "WrenchJaw")
		PropFactory.box(root, Vector3(0.28, 0.22, 0.10), Vector3(0.48, 1.30, -0.03), Color(0.92, 0.72, 0.22), Vector3.ZERO, null, "Multimeter")
		PropFactory.box(root, Vector3(0.18, 0.10, 0.02), Vector3(0.48, 1.33, -0.085), Color(0.22, 0.55, 0.38), Vector3.ZERO, PropFactory.mat(Color(0.22, 0.55, 0.38), 0.35), "MultimeterScreen")
		PropFactory.cyl(root, 0.035, 0.035, 0.03, Vector3(0.40, 1.22, -0.09), Color(0.12, 0.14, 0.18), Vector3(90, 0, 0), null, 12, "MultimeterDial")
		PropFactory.cyl(root, 0.035, 0.035, 0.03, Vector3(0.56, 1.22, -0.09), Color(0.12, 0.14, 0.18), Vector3(90, 0, 0), null, 12, "MultimeterDial")
		PropFactory.box(root, Vector3(0.28, 0.045, 0.12), Vector3(0.42, 1.06, -0.05), metal, Vector3.ZERO, null, "SolderStand")
		PropFactory.cyl(root, 0.025, 0.032, 0.26, Vector3(0.36, 1.16, -0.06), Color(0.82, 0.34, 0.22), Vector3(0, 0, -18), null, 10, "SolderingIron")
		PropFactory.cyl(root, 0.07, 0.07, 0.06, Vector3(0.78, 1.20, -0.03), Color(0.30, 0.68, 0.90), Vector3(90, 0, 0), null, 14, "WireSpool")
		PropFactory.cyl(root, 0.04, 0.04, 0.09, Vector3(0.78, 1.20, -0.03), Color(0.18, 0.22, 0.28), Vector3(90, 0, 0), null, 12, "WireSpoolHub")
		for i in 3:
			PropFactory.box(root, Vector3(0.34, 0.16, 0.24), Vector3(-0.62 + float(i) * 0.44, 0.35, -0.02), bin_cols[i], Vector3.ZERO, null, "ToolBin")
	else:
		# Outils d'atelier : perceuse, scie, marteaux, serre-joint, batteries.
		PropFactory.box(root, Vector3(0.34, 0.18, 0.16), Vector3(-0.62, 1.36, -0.04), Color(0.92, 0.66, 0.20), Vector3.ZERO, null, "DrillBody")
		PropFactory.box(root, Vector3(0.14, 0.28, 0.13), Vector3(-0.70, 1.18, -0.04), Color(0.16, 0.18, 0.22), Vector3(0, 0, -8), null, "DrillGrip")
		PropFactory.cyl(root, 0.045, 0.045, 0.18, Vector3(-0.40, 1.36, -0.04), metal_light, Vector3(0, 0, 90), null, 12, "DrillChuck")
		PropFactory.cyl(root, 0.018, 0.018, 0.12, Vector3(-0.27, 1.36, -0.04), metal, Vector3(0, 0, 90), null, 8, "DrillBit")
		PropFactory.cyl(root, 0.22, 0.22, 0.035, Vector3(0.12, 1.34, -0.04), metal_light, Vector3(90, 0, 0), null, 20, "SawBlade")
		PropFactory.cyl(root, 0.17, 0.17, 0.045, Vector3(0.12, 1.34, -0.045), Color(0.68, 0.72, 0.76), Vector3(90, 0, 0), null, 20, "SawBladeInner")
		PropFactory.box(root, Vector3(0.26, 0.13, 0.14), Vector3(0.26, 1.42, -0.06), Color(0.80, 0.28, 0.24), Vector3(0, 0, 14), null, "SawGuard")
		PropFactory.cyl(root, 0.045, 0.045, 0.09, Vector3(0.12, 1.34, -0.09), Color(0.16, 0.18, 0.22), Vector3(90, 0, 0), null, 12, "SawHub")
		for i in 2:
			var x := 0.56 + float(i) * 0.22
			PropFactory.box(root, Vector3(0.05, 0.44, 0.045), Vector3(x, 1.24, -0.02), Color(0.64, 0.46, 0.28) if i == 0 else Color(0.30, 0.32, 0.36), Vector3.ZERO, null, "HammerHandle")
			PropFactory.box(root, Vector3(0.16, 0.09, 0.08), Vector3(x, 1.44, -0.03), metal, Vector3.ZERO, null, "HammerHead")
		PropFactory.box(root, Vector3(0.055, 0.48, 0.05), Vector3(-0.16, 1.10, -0.01), Color(0.24, 0.46, 0.72), Vector3(0, 0, 4), null, "ClampBar")
		PropFactory.box(root, Vector3(0.20, 0.055, 0.07), Vector3(-0.11, 1.33, -0.02), Color(0.24, 0.46, 0.72), Vector3.ZERO, null, "ClampJawTop")
		PropFactory.box(root, Vector3(0.16, 0.045, 0.06), Vector3(-0.13, 0.92, -0.02), metal, Vector3.ZERO, null, "ClampJawLow")
		for i in 3:
			var battery_col := Color(0.24, 0.28, 0.34) if i == 0 else (Color(0.92, 0.66, 0.20) if i == 1 else Color(0.32, 0.50, 0.42))
			PropFactory.box(root, Vector3(0.30, 0.17, 0.24), Vector3(-0.60 + float(i) * 0.46, 0.36, -0.02), battery_col, Vector3.ZERO, null, "PowerToolBattery")
	return root

func _add_wall_vending(pos: Vector3, node_name: String = "VendingMachine") -> Node3D:
	## Distributeur automatique procédural original : caisson sombre, vitrine et bacs colorés.
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	add_child(root)
	var w := 0.82
	var d := 0.68
	var h := 2.05
	var body := Color(0.13, 0.20, 0.30)
	var trim := Color(0.25, 0.62, 0.78)
	PropFactory.box(root, Vector3(w, h - 0.12, d), Vector3(0, (h - 0.12) * 0.5 + 0.06, 0), body, Vector3.ZERO, null, "VendingBody")
	PropFactory.box(root, Vector3(w + 0.04, 0.12, d + 0.04), Vector3(0, 0.06, 0), Color(0.08, 0.11, 0.16), Vector3.ZERO, null, "VendingBase")
	PropFactory.box(root, Vector3(w + 0.03, 0.12, d + 0.03), Vector3(0, h - 0.06, 0), trim.darkened(0.25), Vector3.ZERO, null, "VendingTop")
	# Vitrine à gauche, colonne de paiement à droite : vitre translucide devant les canettes,
	# fond clair derrière, cadre et meneaux sombres devant.
	var dx := -0.12
	PropFactory.box(root, Vector3(0.52, 0.98, 0.05), Vector3(dx, 1.36, -d * 0.5 - 0.02), Color(0.08, 0.13, 0.18), Vector3.ZERO, null, "VendingWindowFrame")
	PropFactory.box(root, Vector3(0.44, 0.88, 0.015), Vector3(dx, 1.36, -d * 0.5 - 0.045), Color(0.62, 0.82, 0.92), Vector3.ZERO, PropFactory.mat(Color(0.55, 0.78, 0.88), 0.35, 0.3), "VendingWindow")
	for row in 4:
		var ry := 1.00 + float(row) * 0.22
		PropFactory.box(root, Vector3(0.36, 0.025, 0.03), Vector3(dx, ry - 0.075, -d * 0.5 - 0.065), Color(0.70, 0.78, 0.84), Vector3.ZERO, null, "VendingShelf")
		for col_i in 4:
			var cx := dx - 0.135 + float(col_i) * 0.09
			var can_col := Color(0.84, 0.30, 0.24) if (row + col_i) % 3 == 0 else (Color(0.26, 0.62, 0.88) if (row + col_i) % 3 == 1 else Color(0.92, 0.72, 0.28))
			PropFactory.cyl(root, 0.035, 0.035, 0.10, Vector3(cx, ry, -d * 0.5 - 0.07), can_col, Vector3.ZERO, null, 10, "VendingCan")
	PropFactory.box(root, Vector3(0.44, 0.88, 0.012), Vector3(dx, 1.36, -d * 0.5 - 0.115), Color(0.78, 0.92, 1.0, 0.16), Vector3.ZERO, PropFactory.mat(Color(0.78, 0.92, 1.0, 0.16), 0.08, 0.05), "VendingGlass")
	PropFactory.box(root, Vector3(0.50, 0.05, 0.03), Vector3(dx, 1.805, -d * 0.5 - 0.12), Color(0.08, 0.13, 0.18), Vector3.ZERO, null, "VendingMullionTop")
	PropFactory.box(root, Vector3(0.50, 0.05, 0.03), Vector3(dx, 0.915, -d * 0.5 - 0.12), Color(0.08, 0.13, 0.18), Vector3.ZERO, null, "VendingMullionBottom")
	PropFactory.box(root, Vector3(0.05, 0.90, 0.03), Vector3(dx - 0.25, 1.36, -d * 0.5 - 0.12), Color(0.08, 0.13, 0.18), Vector3.ZERO, null, "VendingMullionLeft")
	PropFactory.box(root, Vector3(0.05, 0.90, 0.03), Vector3(dx + 0.25, 1.36, -d * 0.5 - 0.12), Color(0.08, 0.13, 0.18), Vector3.ZERO, null, "VendingMullionRight")
	PropFactory.box(root, Vector3(0.045, 0.52, 0.01), Vector3(dx - 0.10, 1.50, -d * 0.5 - 0.124), Color(1.0, 1.0, 1.0, 0.22), Vector3(0, 0, -18), PropFactory.mat(Color(1.0, 1.0, 1.0, 0.22), 0.2, 0.05), "VendingGlassGlint")
	PropFactory.box(root, Vector3(w - 0.16, 0.10, 0.03), Vector3(0, 1.95, -d * 0.5 - 0.035), Color(0.75, 0.92, 1.0), Vector3.ZERO, PropFactory.mat(Color(0.55, 0.85, 1.0), 1.2), "VendingLightBar")
	PropFactory.box(root, Vector3(0.16, 0.30, 0.04), Vector3(w * 0.5 - 0.13, 0.78, -d * 0.5 - 0.03), Color(0.20, 0.25, 0.32), Vector3.ZERO, null, "VendingPayPanel")
	PropFactory.box(root, Vector3(0.09, 0.05, 0.025), Vector3(w * 0.5 - 0.13, 0.86, -d * 0.5 - 0.06), Color(0.30, 0.90, 0.60), Vector3.ZERO, PropFactory.mat(Color(0.30, 0.90, 0.60), 0.8), "VendingDisplay")
	PropFactory.cyl(root, 0.025, 0.025, 0.02, Vector3(w * 0.5 - 0.13, 0.72, -d * 0.5 - 0.055), Color(0.82, 0.84, 0.88), Vector3(90, 0, 0), null, 10, "VendingCoinSlot")
	PropFactory.box(root, Vector3(w - 0.22, 0.20, 0.05), Vector3(0, 0.32, -d * 0.5 - 0.02), Color(0.06, 0.08, 0.12), Vector3.ZERO, null, "VendingSlotFrame")
	PropFactory.box(root, Vector3(w - 0.32, 0.12, 0.03), Vector3(0, 0.32, -d * 0.5 - 0.05), Color(0.16, 0.22, 0.30), Vector3.ZERO, null, "VendingSlotFlap")
	return root

func _add_wall_picture(pos: Vector3, w: float, h: float, style: String, node_name: String) -> Node3D:
	## Cadre ou affiche murale original (procédural), face -Z (mur nord).
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	add_child(root)
	var frame_col := Color(0.20, 0.23, 0.28)
	var mat_col := Color(0.92, 0.90, 0.82)
	match style:
		"skyline":
			frame_col = Color(0.34, 0.24, 0.16)
		"blueprint":
			frame_col = Color(0.14, 0.18, 0.24)
			mat_col = Color(0.10, 0.24, 0.42)
		"maintenance":
			frame_col = Color(0.18, 0.22, 0.28)
			mat_col = Color(0.94, 0.90, 0.76)
	PropFactory.box(root, Vector3(w, h, 0.06), Vector3(0, 0, 0.0), frame_col, Vector3.ZERO, null, "PictureFrame")
	PropFactory.box(root, Vector3(w - 0.12, h - 0.12, 0.035), Vector3(0, 0, -0.03), mat_col, Vector3.ZERO, null, "PictureMat")
	var aw := w - 0.20
	var ah := h - 0.20
	if style == "skyline":
		PropFactory.box(root, Vector3(aw, ah * 0.62, 0.02), Vector3(0, ah * 0.19, -0.055), Color(0.92, 0.62, 0.36), Vector3.ZERO, null, "PictureSky")
		PropFactory.box(root, Vector3(aw, ah * 0.26, 0.022), Vector3(0, -ah * 0.12, -0.058), Color(0.72, 0.36, 0.28), Vector3.ZERO, null, "PictureHills")
		PropFactory.cyl(root, ah * 0.15, ah * 0.15, 0.025, Vector3(aw * 0.24, ah * 0.22, -0.065), Color(1.0, 0.86, 0.46), Vector3(90, 0, 0), PropFactory.mat(Color(1.0, 0.84, 0.42), 0.5), 20, "PictureSun")
		for i in 3:
			PropFactory.box(root, Vector3(aw * (0.15 + 0.03 * i), ah * (0.22 + 0.08 * i), 0.03), Vector3(-aw * 0.28 + float(i) * aw * 0.24, -ah * 0.34 + ah * float(i) * 0.05, -0.066), Color(0.12, 0.20, 0.34), Vector3.ZERO, null, "PictureBuilding")
		PropFactory.box(root, Vector3(aw * 0.30, ah * 0.05, 0.03), Vector3(aw * 0.20, ah * 0.38, -0.064), Color(0.96, 0.86, 0.78), Vector3.ZERO, null, "PictureCloud")
	elif style == "blueprint":
		var cyan := Color(0.55, 0.86, 1.0)
		for i in 3:
			PropFactory.box(root, Vector3(aw - 0.10, 0.025, 0.02), Vector3(0, -ah * 0.28 + float(i) * ah * 0.28, -0.056), Color(0.35, 0.65, 0.88, 0.8), Vector3.ZERO, null, "BlueprintLine")
			PropFactory.box(root, Vector3(0.025, ah - 0.10, 0.02), Vector3(-aw * 0.30 + float(i) * aw * 0.30, 0, -0.056), Color(0.35, 0.65, 0.88, 0.8), Vector3.ZERO, null, "BlueprintLine")
		PropFactory.cyl(root, ah * 0.23, ah * 0.23, 0.03, Vector3(0.0, 0.02, -0.062), cyan, Vector3(90, 0, 0), null, 20, "BlueprintGear")
		PropFactory.cyl(root, ah * 0.11, ah * 0.11, 0.035, Vector3(0.0, 0.02, -0.066), mat_col, Vector3(90, 0, 0), null, 16, "BlueprintGearHub")
		PropFactory.box(root, Vector3(aw * 0.42, 0.03, 0.022), Vector3(-aw * 0.18, ah * 0.32, -0.06), cyan, Vector3.ZERO, null, "BlueprintDimension")
	else:
		PropFactory.box(root, Vector3(aw, ah * 0.20, 0.022), Vector3(0, ah * 0.33, -0.058), Color(0.82, 0.28, 0.22), Vector3.ZERO, null, "PosterHeader")
		PropFactory.box(root, Vector3(aw * 0.74, ah * 0.09, 0.022), Vector3(-aw * 0.02, ah * 0.33, -0.064), Color(0.98, 0.92, 0.82), Vector3.ZERO, null, "PosterHeaderStripe")
		PropFactory.box(root, Vector3(0.065, ah * 0.36, 0.025), Vector3(-aw * 0.06, 0.0, -0.062), Color(0.24, 0.30, 0.38), Vector3(0, 0, -32), null, "PosterWrenchHandle")
		PropFactory.box(root, Vector3(ah * 0.22, 0.07, 0.03), Vector3(-aw * 0.18, ah * 0.14, -0.064), Color(0.24, 0.30, 0.38), Vector3(0, 0, -32), null, "PosterWrenchHead")
		for i in 3:
			PropFactory.box(root, Vector3(aw * 0.62, 0.03, 0.022), Vector3(-aw * 0.08, -ah * 0.16 - float(i) * ah * 0.10, -0.058), Color(0.32, 0.38, 0.44), Vector3.ZERO, null, "PosterLine")
	PropFactory.box(root, Vector3(0.05, ah * 0.72, 0.012), Vector3(-aw * 0.30, 0.0, -0.072), Color(1.0, 1.0, 1.0, 0.16), Vector3(0, 0, -20), PropFactory.unique_mat(Color(1.0, 1.0, 1.0, 0.16), 0.0, 0.1), "PictureGlassSheen")
	return root

func _add_wall_window(pos: Vector3, width_z: float, height_y: float, style: int, node_name: String) -> Node3D:
	## Fenêtre murale originale (procédurale) sur le mur ouest, cadrée et éclairée.
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	add_child(root)
	var frame_col := Color(0.86, 0.90, 0.94)
	var frame_dark := Color(0.55, 0.63, 0.72)
	PropFactory.box(root, Vector3(0.16, 0.10, width_z + 0.16), Vector3(0.0, height_y * 0.5 - 0.05, 0), frame_col, Vector3.ZERO, null, "WindowFrameTop")
	PropFactory.box(root, Vector3(0.20, 0.11, width_z + 0.22), Vector3(0.02, -height_y * 0.5 + 0.055, 0), frame_col, Vector3.ZERO, null, "WindowSill")
	PropFactory.box(root, Vector3(0.16, height_y, 0.10), Vector3(0.0, 0, -width_z * 0.5 + 0.05), frame_col, Vector3.ZERO, null, "WindowJambL")
	PropFactory.box(root, Vector3(0.16, height_y, 0.10), Vector3(0.0, 0, width_z * 0.5 - 0.05), frame_col, Vector3.ZERO, null, "WindowJambR")
	PropFactory.box(root, Vector3(0.12, height_y - 0.16, 0.06), Vector3(0.0, 0, 0), frame_dark, Vector3.ZERO, null, "WindowMullionV")
	PropFactory.box(root, Vector3(0.11, 0.06, width_z - 0.16), Vector3(0.0, 0.02, 0), frame_dark, Vector3.ZERO, null, "WindowMullionH")
	var sky_top := Color(0.48, 0.74, 0.92) if style == 0 else Color(0.30, 0.38, 0.62)
	var sky_low := Color(0.80, 0.90, 0.96) if style == 0 else Color(0.50, 0.44, 0.62)
	PropFactory.box(root, Vector3(0.02, height_y - 0.16, width_z - 0.16), Vector3(-0.035, 0, 0), sky_top, Vector3.ZERO, PropFactory.unique_mat(sky_top, 0.25, 0.4), "WindowSky")
	PropFactory.box(root, Vector3(0.024, (height_y - 0.16) * 0.45, width_z - 0.16), Vector3(-0.030, -(height_y - 0.16) * 0.275, 0), sky_low, Vector3.ZERO, PropFactory.unique_mat(sky_low, 0.25, 0.4), "WindowHorizon")
	var skyline_col := Color(0.22, 0.32, 0.46) if style == 0 else Color(0.16, 0.18, 0.32)
	for i in 4:
		var bz := -width_z * 0.34 + float(i) * width_z * 0.22
		var bh := 0.22 + 0.10 * float((i + style) % 3)
		PropFactory.box(root, Vector3(0.026, bh, width_z * 0.16), Vector3(-0.020, -height_y * 0.5 + 0.16 + bh * 0.5, bz), skyline_col, Vector3.ZERO, null, "WindowSkyline")
		if (i + style) % 2 == 0:
			PropFactory.box(root, Vector3(0.03, 0.045, width_z * 0.08), Vector3(-0.012, -height_y * 0.5 + 0.19 + bh * 0.5, bz), Color(1.0, 0.86, 0.48), Vector3.ZERO, PropFactory.mat(Color(1.0, 0.82, 0.40), 0.6), "WindowSkylineLight")
	if style == 0:
		PropFactory.cyl(root, 0.13, 0.13, 0.02, Vector3(-0.012, height_y * 0.20, width_z * 0.24), Color(1.0, 0.88, 0.52), Vector3(0, 0, 90), PropFactory.mat(Color(1.0, 0.84, 0.44), 0.4), 20, "WindowSun")
	else:
		PropFactory.cyl(root, 0.11, 0.11, 0.02, Vector3(-0.012, height_y * 0.22, width_z * 0.22), Color(0.90, 0.92, 1.0), Vector3(0, 0, 90), PropFactory.mat(Color(0.85, 0.90, 1.0), 0.4), 20, "WindowMoon")
	var glass_mat := PropFactory.unique_mat(Color(0.86, 0.96, 1.0, 0.16), 0.1, 0.1)
	PropFactory.box(root, Vector3(0.012, height_y * 0.52, 0.05), Vector3(0.065, 0.05, -width_z * 0.22), Color.WHITE, Vector3(25, 0, 0), glass_mat, "WindowGlassGlint")
	PropFactory.box(root, Vector3(0.012, height_y * 0.28, 0.035), Vector3(0.065, 0.18, -width_z * 0.08), Color.WHITE, Vector3(25, 0, 0), glass_mat, "WindowGlassGlint")
	return root

func _build_cash_desk_extras() -> void:
	## Comptoir principal de la boutique : la caisse ajoute un second écran côté visible
	## et un habillage doré à liseré lumineux.
	var old := get_node_or_null("CashDeskExtras")
	if old != null:
		remove_child(old)
		old.queue_free()
	var level := game.cash_desk_level if game != null else 0
	if level <= 0:
		return
	var root := Node3D.new()
	root.name = "CashDeskExtras"
	add_child(root)
	_apply_flat_shadow_policy(root)
	var gold_mat := PropFactory.mat(COL_GOLD, 0.25, 0.34, 0.55)
	var gold_dark := PropFactory.mat(Color(0.90, 0.66, 0.24), 0.12, 0.42, 0.45)
	var accent := COL_CYAN
	var accent_mat := PropFactory.mat(accent, 1.9)
	var dark := Color(0.08, 0.10, 0.13)
	# Second écran de caisse sur la tablette de l'autre côté du comptoir.
	var base_pos := Vector3(-1.04, 1.12, -2.32)
	PropFactory.box(root, Vector3(0.32, 0.06, 0.26), base_pos + Vector3(0, 0.03, 0), dark)
	PropFactory.box(root, Vector3(0.12, 0.16, 0.10), base_pos + Vector3(0, 0.14, 0), dark)
	PropFactory.box(root, Vector3(0.42, 0.30, 0.06), base_pos + Vector3(0.0, 0.32, 0), dark, Vector3(-8, 12, 0))
	PropFactory.box(root, Vector3(0.34, 0.22, 0.014), base_pos + Vector3(0.02, 0.32, -0.045), accent, Vector3(-8, 12, 0), accent_mat)
	# Galon doré et liseré lumineux sur le nez du comptoir.
	PropFactory.box(root, Vector3(3.40, 0.045, 0.045), Vector3(0, 1.085, -2.75), COL_GOLD, Vector3.ZERO, gold_mat, "CashDeskGoldEdge")
	PropFactory.box(root, Vector3(3.10, 0.04, 0.03), Vector3(0, 1.035, -2.76), accent, Vector3.ZERO, accent_mat, "CashDeskLed")
	# Habillage doré des deux extrémités du comptoir (counter_sides : x = ±1,66 m).
	for sx in [-1.0, 1.0]:
		PropFactory.box(root, Vector3(0.035, 0.68, 0.68), Vector3(float(sx) * 1.672, 0.51, -2.35), COL_GOLD, Vector3.ZERO, gold_dark, "CashDeskEndCap")

func _add_sign_star(parent: Node3D, x: float, y: float, z: float, half: float, mat: StandardMaterial3D) -> void:
	## Étoile à quatre branches en relief (croix de barres dorées + cœur lumineux).
	PropFactory.box(parent, Vector3(half * 2.0, half * 0.52, 0.07), Vector3(x, y, z), COL_GOLD, Vector3.ZERO, mat, "ShopLevelStar")
	PropFactory.box(parent, Vector3(half * 0.52, half * 2.0, 0.07), Vector3(x, y, z), COL_GOLD, Vector3.ZERO, mat, "ShopLevelStar")
	PropFactory.box(parent, Vector3(half * 1.2, half * 0.40, 0.06), Vector3(x, y, z), COL_GOLD, Vector3(0, 0, 45), mat, "ShopLevelStar")
	PropFactory.box(parent, Vector3(half * 1.2, half * 0.40, 0.06), Vector3(x, y, z), COL_GOLD, Vector3(0, 0, -45), mat, "ShopLevelStar")
	PropFactory.sphere(parent, half * 0.42, Vector3(x, y, z - 0.02), Color(1.0, 0.92, 0.62), Vector3(1.0, 1.0, 0.7), PropFactory.mat(Color(1.0, 0.88, 0.48), 1.8), "ShopLevelStarCore")

func _build_shop_level_extras() -> void:
	## Enseigne de la boutique : chaque niveau de boutique ajoute une étoile dorée au-dessus
	## du cadre ; les niveaux 4 et 5 reçoivent des ailes dorées.
	var old := get_node_or_null("ShopLevelExtras")
	if old != null:
		remove_child(old)
		old.queue_free()
	var level := game.shop_level_index if game != null else 0
	if level <= 0:
		return
	var root := Node3D.new()
	root.name = "ShopLevelExtras"
	root.position = SHOP_SIGN_CENTER
	add_child(root)
	_apply_flat_shadow_policy(root)
	var gold_mat := PropFactory.mat(Color(1.0, 0.70, 0.20), 0.18, 0.36, 0.5)
	var glow_mat := PropFactory.mat(Color(1.0, 0.76, 0.28), 0.85 + 0.10 * float(level), 0.34, 0.4)
	# Corniche dorée sur le haut du cadre de l'enseigne (cadre : y local 0,51, façade z local -0,06).
	PropFactory.box(root, Vector3(4.96, 0.095, 0.22), Vector3(0, 0.565, -0.10), COL_GOLD, Vector3.ZERO, gold_mat, "ShopSignGoldCrest")
	for sx in [-1.0, 1.0]:
		PropFactory.sphere(root, 0.075, Vector3(float(sx) * 2.46, 0.60, -0.10), COL_GOLD.lightened(0.1), Vector3.ONE, gold_mat, "ShopSignCrestFinial")
	# Une étoile dorée par niveau de boutique, au-dessus de la corniche.
	var count := clampi(level, 1, 4)
	var star_half := 0.17 if level >= 4 else 0.14
	for i in count:
		var x := (float(i) - float(count - 1) * 0.5) * 0.50
		PropFactory.cyl(root, 0.022, 0.04, 0.14, Vector3(x, 0.665, -0.10), COL_GOLD, Vector3.ZERO, gold_mat, 8, "ShopLevelPeg")
		_add_sign_star(root, x, 0.86, -0.12, star_half, glow_mat)
	if level >= 4:
		# Ailes dorées déployées de chaque côté de l'enseigne.
		for sx in [-1.0, 1.0]:
			for k in 3:
				var wing_len := 0.62 - 0.10 * float(k)
				PropFactory.box(root, Vector3(wing_len, 0.10, 0.09), Vector3(float(sx) * (2.30 + wing_len * 0.42), 0.40 - 0.13 * float(k), -0.06), COL_GOLD, Vector3(0, 0, float(sx) * (16.0 + 7.0 * float(k))), gold_mat, "ShopSignWing")
			PropFactory.sphere(root, 0.08, Vector3(float(sx) * 2.83, 0.30, -0.08), Color(0.62, 0.92, 1.0), Vector3.ONE, PropFactory.mat(Color(0.62, 0.92, 1.0), 2.2), "ShopSignWingLight")

func _build_room_colliders() -> void:
	for room in game.c.rooms:
		var body := StaticBody3D.new()
		body.name = "RoomPick_" + str(room.id)
		body.position = Vector3(room.pos.x, 0.0, room.pos.y)
		body.collision_layer = 2
		body.collision_mask = 0
		body.set_meta("room_id", str(room.id))
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(13.9, 0.3, 7.9)
		shape.shape = box
		body.add_child(shape)
		add_child(body)
